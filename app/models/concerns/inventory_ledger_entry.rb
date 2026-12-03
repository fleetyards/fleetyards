# frozen_string_literal: true

module InventoryLedgerEntry
  extend ActiveSupport::Concern
  include CraftedPart

  CATEGORIES = {
    commodity: 0,
    component: 1,
    weapon: 2,
    equipment: 3,
    ammunition: 4,
    consumable: 5,
    other: 6,
    armor: 7,
    clothing: 8,
    tool: 9,
    container: 10
  }.freeze

  # The category a piece of catalogue equipment is filed under, by its type.
  # Mirrored by INVENTORY_EQUIPMENT_TYPES in the frontend, which browses each
  # category's slice, so a deposit lands where the picker would have filed it.
  # Medical gear stays under equipment, where it was filed before consumables
  # could pick it: contract progress matches deposits on the category.
  CATEGORIES_BY_EQUIPMENT_TYPE = {
    "weapon" => "weapon",
    "armor" => "armor",
    "undersuit" => "armor",
    "clothing" => "clothing",
    "tool" => "tool",
    "mining_gadget" => "tool",
    "hacking_tool" => "tool",
    "container" => "container",
    "weapon_attachment" => "ammunition",
    "medical" => "equipment",
    "sustenance" => "consumable",
    "carryable" => "other",
    "flair" => "other"
  }.freeze

  # item_type reaches us from the client, and a polymorphic belongs_to would
  # happily point an entry at any model in the app — including records the
  # signed-in user cannot see, whose name would then be copied onto the entry.
  ITEM_TYPES = %w[Commodity Component Equipment].freeze

  UNITS = {scu: 0, units: 1}.freeze

  # Only bulk cargo is measured in SCU; gear is counted per piece. "other" is
  # the escape hatch for anything that does not fit either habit.
  UNITS_BY_CATEGORY = {
    "commodity" => ["scu"],
    "component" => ["units"],
    "weapon" => ["units"],
    "equipment" => ["units"],
    "ammunition" => ["units"],
    "consumable" => ["units"],
    "other" => UNITS.keys.map(&:to_s),
    "armor" => ["units"],
    "clothing" => ["units"],
    "tool" => ["units"],
    "container" => ["units"]
  }.freeze

  # The units an entry may be recorded in. The category answers for almost
  # everything -- bulk cargo in SCU, gear per piece -- but the game hands out 56
  # commodities a piece at a time, and a crafting recipe asks for a number of
  # them rather than a volume, so an inventory has to be able to say the same.
  #
  # Widened, never flipped: a counted commodity is still sold by the crate, and
  # every commodity position ever recorded is in SCU. `units` joins `scu` rather
  # than replacing it, so no holding anyone has written down stops validating.
  #
  # The item carries the answer, not the category -- `commodity_type` does not
  # predict it, the minerals splitting nine counted to ten bulk. A free-text
  # position points at nothing and keeps the SCU-only rule: we have no idea
  # what a line reading "hadanite" is counting.
  #
  # On the module rather than in `class_methods`, because `FleetContractItem`
  # asks the same question and is not a ledger entry.
  def self.units_for_category(category, item = nil)
    allowed = UNITS_BY_CATEGORY.fetch(category.to_s, UNITS.keys.map(&:to_s))

    item.try(:counted?) ? allowed | [UNITS.keys.last.to_s] : allowed
  end

  def self.category_for_equipment(equipment_type)
    CATEGORIES_BY_EQUIPMENT_TYPE.fetch(equipment_type.to_s, "equipment")
  end

  # Each catalogue record a list of stock positions points at, keyed by
  # `[item_type, item_id]`, so a row can link to the item's page. One query per
  # catalogue rather than one per row.
  def self.linked_items(positions)
    positions
      .filter_map { |position| [position.item_type, position.item_id] if position.try(:item_id).present? }
      .select { |item_type, _| item_type.in?(ITEM_TYPES) }
      .group_by(&:first)
      .flat_map { |item_type, pairs| linked_items_scope(item_type.constantize).where(id: pairs.map(&:last)).to_a }
      .index_by { |record| [record.class.name, record.id] }
  end

  # Each record comes with the attachments its picture is read from.
  def self.linked_items_scope(klass)
    (klass < ItemViews) ? klass.includes(ItemViews::DISPLAY_IMAGE_PRELOAD) : klass.with_attached_store_image
  end

  # Loads everything `display_image` reads for a page of entries, whose items
  # come from several catalogues at once and so cannot be preloaded through the
  # polymorphic association. Expects `item` to be loaded already.
  def self.preload_images(entries)
    entries = entries.to_a
    preload = ->(records, associations) {
      ActiveRecord::Associations::Preloader.new(records:, associations:).call if records.any?
    }

    preload.call(entries, image_attachment: :blob)

    items = entries.filter_map { |entry| entry.item if entry.referenced_item? }.uniq
    views, others = items.partition { |item| item.is_a?(ItemViews) }
    preload.call(views, ItemViews::DISPLAY_IMAGE_PRELOAD)
    preload.call(others, store_image_attachment: :blob)
  end

  # A component or a piece of equipment is shown by its angled render where it
  # has one; a commodity has only the store image.
  def self.item_image_attr(item)
    return item.angled_image_attr if item.respond_to?(:angled_image_attr)

    :store_image if item.respond_to?(:store_image) && item.store_image.attached?
  end

  # The recipes the crafted lots among these rows were made from, in one
  # query, keyed by id.
  def self.crafted_blueprints(rows)
    ids = rows.filter_map { |row| row.try(:crafted_blueprint_id) if row.try(:has_attribute?, :crafted_blueprint_id) }

    return {} if ids.empty?

    ::Blueprint.where(id: ids.uniq).index_by(&:id)
  end

  ENTRY_TYPES = {deposit: 0, withdrawal: 1}.freeze

  # What makes two entries the same stock position, and so the columns no single
  # entry may move on its own -- `InventoryStock#update_stock_item` moves all of
  # them together or none.
  POSITION_COLUMNS = %w[name category unit].freeze

  DEFAULT_SORTING_PARAMS = ["created_at desc"]
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc",
    "quantity asc", "quantity desc",
    "quality asc", "quality desc",
    "category asc", "category desc",
    "entryType asc", "entryType desc",
    "createdAt asc", "createdAt desc"
  ]

  included do
    belongs_to :item, polymorphic: true, optional: true

    # The transfer that wrote this entry, if one did. Both ledger tables point
    # at the same `inventory_transfers`, because a transfer may have one end in
    # each of them.
    belongs_to :inventory_transfer, optional: true

    scope :from_transfers, -> { where.not(inventory_transfer_id: nil) }

    # A deposit made straight into a contract's destination and filed under it,
    # so goods gathered in place count the way a delivery would. Who may file
    # one is `Contracts::DepositLink`'s question; the contributor is written
    # down here for the same reason it is on a transfer -- it is whose share of
    # the reward the goods earn.
    belongs_to :fleet_contract, optional: true
    belongs_to :fleet_contract_contributor, class_name: "User", optional: true

    validate :filed_into_the_contracts_destination,
      if: -> { fleet_contract_id? && will_save_change_to_fleet_contract_id? }

    after_commit :check_contract_fulfilment, on: %i[create update], if: :counts_towards_contract_now?

    has_one_attached :image

    enum :category, CATEGORIES
    enum :unit, UNITS
    enum :entry_type, ENTRY_TYPES

    validates :name, presence: true
    validates :image, no_vector_image: true
    validates :quantity, numericality: {greater_than: 0}
    validates :quality, numericality: {greater_than_or_equal_to: 0, less_than_or_equal_to: 1000}, allow_nil: true
    validates :item_type, inclusion: {in: ITEM_TYPES}, allow_blank: true
    validates :item_type, presence: true, if: :item_id?
    validate :withdrawal_does_not_exceed_stock, if: :withdrawal?
    validate :referenced_item_exists, if: :item_id?
    # A transfer carries a lot as it was recorded, whatever the recipe has
    # become since.
    validate :crafted_from_a_recipe_for_the_item, if: -> { crafting_written? && !from_transfer? }
    # Existing rows predate the pairing, so only entries that touch either side
    # of it have to satisfy it. The item is a third side of it now: repointing a
    # `units` entry from a counted commodity to a bulk one would otherwise store
    # a pairing the API would never have accepted.
    validate :unit_fits_category, if: -> {
      new_record? || will_save_change_to_unit? || will_save_change_to_category? ||
        will_save_change_to_item_id? || will_save_change_to_item_type?
    }

    # Changing one of these on a single entry moves it out of the position it was
    # in, and any withdrawals left behind land in a position with no deposits, at
    # a negative net that `current_stock` hides.
    #
    # A position having a row did not remove this. It changed the mechanism: the
    # entry used to leave by no longer matching the group key, and now leaves
    # because `assign_position` re-resolves it from these same columns and
    # repoints the foreign key. The outcome is identical, which is easy to
    # confirm by stubbing this out -- the stranded position comes straight back.
    #
    # It stops being reachable when the columns are dropped from the entries and
    # the foreign key is the only way to say which position one is in. That is
    # its own deploy, and this goes with it.
    #
    # An entry alone in its position *is* the position, so it may move itself.
    # Anything else goes through `InventoryStock#update_stock_item`.
    validate :position_is_moved_as_a_whole, if: -> {
      persisted? && POSITION_COLUMNS.any? { |column| will_save_change_to_attribute?(column) }
    }

    before_validation :set_name_from_item

    before_save :assign_position

    # The third door onto goods in flight. `InventoryStock` refuses to destroy
    # an inventory or a position holding them; this one is the entry itself,
    # which every inventory's own `items` endpoint will happily delete.
    #
    # Deleting the withdrawal a pending transfer wrote un-withdraws the stock --
    # the sender has it back -- while the transfer still promises it. Accepting
    # afterwards delivers nothing and still reports success, which is the worst
    # of the three outcomes: measured, a 40 SCU shipment left the source at 60,
    # the delete put it back to 100, and the recipient's inventory ended at 0
    # against a transfer reading `completed`.
    before_destroy :refuse_while_in_transit, prepend: true
  end

  class_methods do
    def inventory_association(association_name)
      belongs_to association_name, touch: true

      # Aliasing a name to itself makes the generated reader call itself, so the
      # canonical association is left alone.
      if association_name != :inventory
        alias_method :inventory, association_name
        alias_attribute :inventory_id, :"#{association_name}_id"
      end

      @inventory_foreign_key = :"#{association_name}_id"
    end

    def inventory_foreign_key
      @inventory_foreign_key
    end

    # The position an entry belongs to. The column is `null: false`, but presence
    # cannot be a validation: `assign_position` fills it in `before_save`, which
    # runs after validations, and it runs there deliberately so a rejected entry
    # leaves no position behind. The database is what enforces it, and a save
    # that bypassed the callback would fail loudly there.
    def position_association(association_name)
      belongs_to association_name, optional: true

      if association_name != :position
        # Both directions: `assign_position` writes it, everything else reads it.
        alias_method :position, association_name
        alias_method :"position=", :"#{association_name}="
        alias_attribute :position_id, :"#{association_name}_id"
      end

      # One filter name for both tables, so the ledger history of a position is
      # fetched the same way whichever kind of inventory it is in. Both names
      # have to be in `ransackable_attributes`: ransack checks the allowlist for
      # the alias while parsing the key, then resolves it and checks again for
      # the column it lands on. Only `positionIdEq` is reachable through the API
      # -- the query schemas set `additionalProperties: false`.
      ransack_alias :position_id, :"#{association_name}_id"

      @position_association_name = association_name
      @position_foreign_key = :"#{association_name}_id"
    end

    def position_foreign_key
      @position_foreign_key
    end

    def position_association_name
      @position_association_name
    end

    def position_class
      reflect_on_association(position_association_name).klass
    end

    delegate :units_for_category, to: ::InventoryLedgerEntry

    def net_quantity_for(inventory_id, name, category, unit, **conditions)
      where(inventory_foreign_key => inventory_id, :name => name, :category => category, :unit => unit, **conditions)
        .sum("CASE WHEN entry_type = 0 THEN quantity ELSE -quantity END")
    end
  end

  # Whether this entry was written by a transfer rather than typed by hand.
  # `FleetInventoryItem` reads it to stay quiet: a transfer announces itself
  # once, and a ten-line shipment must not also send ten "item added"
  # notifications.
  def from_transfer?
    inventory_transfer_id.present?
  end

  # Falls back to the referenced game item's artwork, so an entry pointing at a
  # component looks like that component without anyone uploading a picture.
  def display_image
    return image if image.attached?
    return unless referenced_item?

    attr = item_image_attr
    item.public_send(attr) if attr
  end

  def item_image_attr
    InventoryLedgerEntry.item_image_attr(item)
  end

  # Reading `item` constantizes item_type, so both the name default and the
  # existence check have to wait until the type is known to be one of ours.
  def referenced_item?
    item_type.in?(ITEM_TYPES) && item.present?
  end

  # Entries are never broken by a patch: the row they point at stays, so the
  # name, the image and the stock they carry keep resolving. What changes is
  # that the pickers stop offering the item, and this is what says so, rather
  # than leaving a player to work out why they cannot record more of something
  # they are holding.
  #
  # Asked of the build describing the item rather than of the `version` column
  # on its row. The column names whichever build was loaded last, across every
  # environment, so a ptu load moves it off the live build for every row at
  # once and leaves every live entry claiming to be missing. Measured on the
  # first real ptu load: as a live request 0 of 10 entries reported available,
  # as a ptu request 10 of 10, with each item's live build row sitting there
  # untouched. The build row is the same thing `current_version` resolves
  # against for all three catalogues an entry can name.
  #
  # Entries naming a thing without pointing at one -- most of them -- have
  # nothing to be missing from.
  def item_available?
    return true unless referenced_item?
    return true unless item.respond_to?(:build)

    item.build.present?
  end

  # What one piece costs a cargo grid, in SCU. Bulk cargo is already counted in
  # SCU, so only gear needs the lookup, and only gear the entry actually points
  # at can answer it — a hand-typed "Medpen" has no volume anywhere.
  #
  # The three catalogues keep the figure in different shapes because they were
  # imported years apart: Equipment stores SCU on the row, Component keeps the
  # game's microSCU inside the occupancy blob, and a counted commodity carries
  # the piece it is handed out in. One microSCU is what CIG leaves on a record
  # nobody measured, so it reads as unknown rather than as nothing.
  #
  # A bulk commodity answers nothing here on purpose: it is already recorded in
  # SCU, so `InventoryStockItem#volume_scu` never asks.
  def item_volume
    return unless referenced_item?

    case item
    when ::Equipment then item.volume&.to_f
    when ::Component then component_item_volume
    when ::Commodity then item.piece_volume&.to_f
    end&.then { |volume| volume if volume.positive? }
  end

  private def component_item_volume
    micro_scu = item.inventory_consumption.try(:[], "micro_scu").to_f

    micro_scu / 1_000_000 if micro_scu > 1.0
  end

  # Only goods arriving count, and only where the contract wants them: a
  # transfer writes its own entries, so one filed here would count twice.
  private def filed_into_the_contracts_destination
    if !deposit? || from_transfer?
      errors.add(:fleet_contract_id, :not_a_deposit)
    elsif fleet_contract.blank? || fleet_contract.destination != inventory
      errors.add(:fleet_contract_id, :not_its_destination)
    end
  end

  private def check_contract_fulfilment
    ::Contracts::Fulfilment.new(fleet_contract).call
  end

  # Filed just now, or renamed onto the line it was meant for -- which may be
  # the last one the contract was waiting on.
  private def counts_towards_contract_now?
    return false unless fleet_contract_id?

    previously_new_record? || saved_changes.keys.intersect?(POSITION_COLUMNS)
  end

  # Only while the transfer is unanswered. Once it is completed, declined,
  # cancelled or expired the entry is history and deleting it is the ordinary
  # act of tidying a ledger.
  private def refuse_while_in_transit
    return unless inventory_transfer&.pending?

    errors.add(:base, :goods_in_transit,
      message: I18n.t("activerecord.errors.messages.entry_goods_in_transit"))
    throw(:abort)
  end

  private def set_name_from_item
    return if name.present?
    return unless referenced_item?

    self.name = item.name
  end

  private def referenced_item_exists
    return unless item_type.in?(ITEM_TYPES)

    errors.add(:item_id, :blank) if item.blank?
  end

  # Resolved on the entry rather than at each call site, because there are five
  # of them -- three controllers, the CSV import, and the fleet restore -- plus
  # the console and the factories, and every one already carries the name,
  # category and unit that decide which position this is.
  #
  # `before_save` rather than `before_validation`: an entry that fails
  # validation must not leave a position behind.
  private def assign_position
    return if inventory.blank?
    return if position_id.present? && POSITION_COLUMNS.none? { |column| will_save_change_to_attribute?(column) }

    self.position = resolve_position
  end

  private def resolve_position
    identity = {name:, category:, unit:}
    scope = inventory.positions

    scope.find_by(identity) || create_position(scope, identity)
  end

  # The savepoint is what keeps the caller's transaction usable when a concurrent
  # deposit of the same position wins the race -- the shape `Inventory.create_for`
  # already uses for provisioning an inventory.
  #
  # Resolving happens before `withdrawal_does_not_exceed_stock` takes its lock on
  # the inventory, and that order is the same on every path, which is what keeps a
  # deposit and a withdrawal from deadlocking against each other.
  private def create_position(scope, identity)
    self.class.transaction(requires_new: true) { scope.create!(identity) }
  rescue ActiveRecord::RecordNotUnique
    scope.find_by!(identity)
  end

  private def position_is_moved_as_a_whole
    return unless position_shared?

    POSITION_COLUMNS.each do |column|
      next unless will_save_change_to_attribute?(column)

      errors.add(column, :position_shared,
        message: "cannot move one entry out of a position -- update the whole position instead")
    end
  end

  # Against the values still in the database, not the ones being written: the
  # position an entry is leaving is the one it is still grouped under.
  private def position_shared?
    self.class
      .where(self.class.inventory_foreign_key => inventory_id)
      .where(
        name: attribute_in_database("name"),
        category: attribute_in_database("category"),
        unit: attribute_in_database("unit")
      )
      .where.not(id: id)
      .exists?
  end

  private def unit_fits_category
    return if category.blank? || unit.blank?

    allowed = self.class.units_for_category(category, (item if referenced_item?))
    return if unit.in?(allowed)

    errors.add(:unit, :inclusion, message: "must be #{allowed.join(" or ")} for #{category} entries")
  end

  # Narrows the stock a withdrawal is checked against to the share it is drawn
  # from. A ledger whose stock is one pool narrows nothing.
  private def balance_conditions
    {}
  end

  private def lot_shortfall_message(current)
    "exceeds the stock at this grade (#{current})"
  end

  private def stock_shortfall_message(current)
    "exceeds current stock (#{current})"
  end

  private def withdrawal_does_not_exceed_stock
    # Stock is derived from the entries rather than stored, so two withdrawals
    # racing each other would both read the same balance and both pass. Taking
    # the inventory row for the rest of the surrounding save transaction makes
    # the second one wait and re-read what the first left behind.
    inventory&.lock! if inventory&.persisted?

    current = self.class.net_quantity_for(inventory_id, name, category, unit, **balance_conditions)

    if quantity > current
      errors.add(:quantity, :insufficient_stock, message: stock_shortfall_message(current))
      return
    end

    withdrawal_does_not_exceed_lot if crafted? || lots_held_apart?
  end

  # The entries of the lot this one belongs to: its position, its grade, and
  # for a crafted part the recipe and grades it was made from.
  private def lot_entries
    lot = self.class.where(
      self.class.inventory_foreign_key => inventory_id, :name => name, :category => category, :unit => unit,
      :quality => quality, :crafted_blueprint_id => crafted_blueprint_id
    )

    crafted_qualities.nil? ? lot.where(crafted_qualities: nil) : lot.where("crafted_qualities = ?::jsonb", crafted_qualities.to_json)
  end

  # Whether every grade is checked as a lot of its own, not only a crafted
  # part. A ledger whose stock is one pool per position does not.
  private def lots_held_apart?
    false
  end

  # A crafted lot is stock of its own: the position holding enough does not
  # mean this lot does, and an overdrawn lot drops out of the stock unseen.
  # Matched on everything `current_stock` groups a lot by, the grade column
  # included.
  private def withdrawal_does_not_exceed_lot
    current = lot_entries.where(balance_conditions).sum("CASE WHEN entry_type = 0 THEN quantity ELSE -quantity END")

    return if quantity <= current

    errors.add(:quantity, :insufficient_stock,
      message: crafted? ? "exceeds the crafted lot's stock (#{current})" : lot_shortfall_message(current))
  end
end
