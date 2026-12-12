# frozen_string_literal: true

class Equipment < ApplicationRecord
  attr_accessor :update_reason, :update_reason_description, :author_id

  # Only an admin action sets `author_id`, so a loader write files nothing. The
  # gate is not tidiness: the UEX sync rewrites all 232 commodities and 1,526 of
  # 4,830 equipment rows a week, and versioning those unconditionally would bury
  # the handful of real edits the way Fleet's touch versions already do.
  # The facts live on the builds now. The columns stay until the next release
  # drops them, so the release still running during a deploy can read them.
  self.ignored_columns += EquipmentBuild::FACTS.map(&:to_s)

  has_paper_trail on: %i[update],
    only: %i[sc_key sc_ref],
    if: ->(record) { record.author_id.present? },
    # `version` is a column here that nothing maintains -- the builds answer for
    # the version -- and paper_trail claims that name for its own accessor unless
    # told otherwise.
    # Component already carries this rename for the same reason.
    version: :paper_trail_version,
    versions: {name: :paper_trail_versions},
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }
  include ActiveStorageVariants
  include AttachmentRansackers
  include ItemPriceConcern
  include SoldAtShop
  include KeyedSlug
  include ScDataVersioned
  include ItemViews

  paginates_per 48
  per_page_steps PageSizes.up_to(max_per_page)

  # What each build of the game says about this item.
  has_many :builds, class_name: "EquipmentBuild", dependent: :destroy
  has_many :cart_items, as: :item, dependent: :delete_all
  has_many :outfit_items, dependent: :delete_all
  has_many :outfit_stored_items, dependent: :delete_all
  before_destroy :release_held_outfit_weapons, prepend: true
  # The build we are being served from, which is the configured one unless its
  # load has not run yet. `current` on its own means *exactly* the configured
  # build and has to keep meaning that -- `ScData::CheckJob` asks it whether the
  # new build has landed -- so the resolution happens here instead.
  #
  # Without it this association is empty for every row during that window, and
  # `retired?`, which is `build.blank?`, told every reader that everything in
  # the catalogue was no longer in the game.
  has_one :build, -> { current(::ScData::Source.current.served) }, class_name: "EquipmentBuild", inverse_of: :equipment

  # The weapon ports this attachment fits, in every retained build.
  has_many :attachment_fits, class_name: "EquipmentAttachment", foreign_key: :attachment_id,
    inverse_of: :attachment, dependent: :destroy

  # Whether the build we are on describes this item, rather than whether the
  # version string on the row still matches it. An exists check rather than a
  # join, so nothing fans out and `current_version(false)` stays the plain table.
  #
  # Overrides ScDataVersioned for equipment only; the other catalogues still
  # compare their column until they have builds of their own.
  scope :current_version, ->(flag = true, source = ::ScData::Source.current) {
    if ActiveModel::Type::Boolean.new.cast(flag)
      where(id: EquipmentBuild.current(served_source(source)).select(:equipment_id))
    else
      all
    end
  }

  # The build a filter resolves against, joined as `equipment_facts`. Two shapes
  # behind one alias, so a ransacker stays a single static expression either way.
  #
  # This one is the catalogue we are on, and an inner join to it *is*
  # `current_version`: a row the build describes has a build row, and a row it
  # does not describe is not in the catalogue. So no column fallback is needed
  # here -- and leaving it out is what keeps the filter on an indexed column.
  #
  # That matters more than it looks. `COALESCE(build, column)` spans two tables,
  # so no index applies and every row has to be touched: measured on 4821 rows,
  # 5.18ms against 0.13ms, with the plan turning from an index scan into a seq
  # scan. Here that is 5ms; on a big table it is the whole query.
  def self.current_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      INNER JOIN equipment_builds AS equipment_facts
        ON equipment_facts.equipment_id = equipment.id
       AND equipment_facts.environment = ?
       AND equipment_facts.version = ?
    SQL
  end

  # Everything: rows only an older build describes, and rows no load ever did.
  # The fallback is unavoidable here, so it is folded into the subquery rather
  # than into each condition -- the ransackers stay identical, and the cost lands
  # only on this path, which is `currentVersion=false` and the admin list.
  def self.all_facts_join(source)
    facts = (EquipmentBuild::FILTERABLE + [:manufacturer_id]).map { |fact| "b.#{fact}" }.join(", ")

    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      LEFT JOIN (
        SELECT e.id AS equipment_id, #{facts}
        FROM equipment e
        LEFT JOIN (
          SELECT DISTINCT ON (equipment_id) *
          FROM equipment_builds
          WHERE environment = ?
          ORDER BY equipment_id, (version = ?) DESC, created_at DESC
        ) b ON b.equipment_id = e.id
      ) AS equipment_facts ON equipment_facts.equipment_id = equipment.id
    SQL
  end

  # One fact, off whichever build the join supplied. Referencing the alias
  # without `with_facts` raises rather than returning the wrong rows, which is
  # the failure mode to want here -- ransack drops a condition it cannot place
  # without saying a word.
  def self.fact_sql(fact)
    Arel.sql("equipment_facts.#{fact}")
  end

  # The newest build of this environment that still describes the item, which is
  # what a record the export dropped falls back to. Without it a retired item
  # would read as nameless, and an inventory entry pointing at one has to
  # resolve to something.
  has_one :last_build,
    -> { newest },
    class_name: "EquipmentBuild", inverse_of: :equipment

  # Not in the build we are on. Said out loud in the API, which until now offered
  # a record the export had dropped as though it were current.
  def retired?
    build.blank?
  end

  # Whether the item has a public page. Hidden variants -- skins, NPC loadouts,
  # event copies -- stay out of the catalogue, so a reference to one says so
  # rather than linking to a 404.
  def listed?
    !hidden
  end

  # Only for an item no build of this environment has described -- one only
  # the PTU has shipped, read on a live page through an inventory entry. Its
  # name lives on that other environment's build now that the row has none.
  has_one :newest_build_anywhere, -> { order(created_at: :desc, id: :desc) },
    class_name: "EquipmentBuild", inverse_of: :equipment

  # The build we are on, or the last one that described the item.
  def facts
    build || last_build || newest_build_anywhere
  end

  # An admin correction is a correction to the build we are on: the facts live
  # there, and the rest of the attributes on the row.
  #
  # The next load overwrites it, and that is the point: the game files hold what
  # is actually in the game, so a wrong value here is a parser bug, and the fix
  # belongs in the parser. Nothing is curated on equipment the way Model splits
  # its `rsi_*` columns from the ones a person maintains.
  #
  # A retired item has no build we are on, and the last one it had is rewritten
  # by nothing, so a fact edit there is refused rather than landing nowhere.
  # The edit form sends every fact with every save, so only a fact that would
  # actually change counts: an image upload on a retired item still goes through.
  def update_with_facts(attributes)
    attributes = attributes.to_h.symbolize_keys
    facts_attributes = attributes.slice(*EquipmentBuild::FACTS)

    current = reload_build if facts_attributes.present?

    if current.nil? && changes_facts?(facts_attributes)
      errors.add(:base, :not_in_current_build)
      return false
    end

    transaction do
      current&.assign_attributes(facts_attributes)
      assign_attributes(attributes.except(*EquipmentBuild::FACTS))

      # The row is saved after the build has its new values, because its slug
      # is made from the name the build now says.
      unless current.nil? || current.valid?
        current.errors.each { |error| errors.add(error.attribute, error.type, **error.options) }
        return false
      end

      raise ActiveRecord::Rollback unless save

      current&.save!

      true
    end || false
  end

  def manufacturer
    facts&.manufacturer
  end

  private def changes_facts?(facts_attributes)
    return false if facts_attributes.empty?

    # Cast the way the build would store them, so "2" and 2 or "torso" and 3
    # compare as the same value.
    proposed = EquipmentBuild.new(facts_attributes)

    facts_attributes.keys.any? { |fact| proposed.public_send(fact) != facts&.public_send(fact) }
  end

  # What a list needs preloaded to read every fact and the manufacturer without
  # a query per row. A row of the default list always has a build we are on, so
  # `last_build` is only worth its query where retired rows are shown as well.
  def self.facts_preload(retired: true)
    builds = retired ? %i[build last_build] : %i[build]

    builds.index_with { :manufacturer }
  end

  EquipmentBuild::FACTS.each do |fact|
    define_method(fact) { facts&.public_send(fact) }
  end

  def hidden?
    hidden.present?
  end

  %i[equipment_type item_type sub_type weapon_class].each do |fact|
    define_method(:"#{fact}_label") { self.class.fact_label(fact, public_send(fact)) }
  end

  def slot_label
    self.class.human_enum_name(:slot, slot)
  end

  def core_compatibility_label
    self.class.human_enum_name(:core_compatibility, core_compatibility)
  end

  def backpack_compatibility_label
    self.class.human_enum_name(:backpack_compatibility, backpack_compatibility)
  end

  # Nothing fills this from the game files: the loadout icons the records name
  # are art the export leaves out on purpose. It is here for the same reason
  # every other catalogue has one -- an upload, and the ledger's fallback to
  # the referenced item's picture.
  has_one_attached :store_image
  ransack_attachment :store_image

  validates :sc_key, uniqueness: true, allow_nil: true

  before_save :update_slugs

  # The game's own split, from AttachDef Type. Armour and clothing join these
  # when the character trees land; they are the same kind of thing worn or
  # carried by a player, and share this table. So do the props a player picks
  # up and carries -- flair, food, portable containers.
  EQUIPMENT_TYPES = %w[
    weapon weapon_attachment tool armor clothing undersuit medical hacking_tool
    mining_gadget flair carryable container sustenance
  ].freeze

  # Kept as free strings rather than an enum: CIG adds weapon classes between
  # builds, and a new one should load rather than raise. Same reasoning as
  # Commodity#commodity_type.
  WEAPON_CLASSES = %w[ballistic energy kinetic frag].freeze

  # The figures a catalogue reader ranks by. An armour piece has no rate of
  # fire, so those sort after everything that has one rather than ahead of it --
  # ransack puts nulls last on either direction.
  SORTABLE_METRICS = %w[
    damageReduction radiationProtection gForceTolerance storage range rateOfFire volume
    alphaDamage dps
  ].freeze

  DEFAULT_SORTING_PARAMS = ["name asc"]
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc",
    "equipmentType asc", "equipmentType desc",
    "itemType asc", "itemType desc",
    "manufacturerName asc", "manufacturerName desc",
    "createdAt asc", "createdAt desc",
    "updatedAt asc", "updatedAt desc"
  ] + SORTABLE_METRICS.flat_map { |metric| ["#{metric} asc", "#{metric} desc"] }

  # Filtering and sorting read the build, through the same fallback as the
  # readers. Each of these shadows a real column of the same name -- a ransacker
  # wins over a column, so every query parameter keeps working untouched.
  # `type` is what makes a comparison numeric or boolean rather than string-wise,
  # the same reason ItemPriceConcern passes it.
  FACT_RANSACK_TYPES = {
    rate_of_fire: :decimal, range: :decimal, storage: :decimal, damage_reduction: :decimal,
    radiation_protection: :decimal, g_force_tolerance: :decimal, volume: :decimal,
    alpha_damage: :decimal, dps: :decimal, hidden: :boolean
  }.freeze

  (EquipmentBuild::FILTERABLE - [:slot]).each do |fact|
    ransacker(fact, type: FACT_RANSACK_TYPES[fact]) { Equipment.fact_sql(fact) }
  end

  # Apart from the formatter, which turns the enum name a client sends into the
  # integer the column stores.
  ransacker :slot, formatter: proc { |v| EquipmentBuild.slots[v] } do
    Equipment.fact_sql(:slot)
  end

  ransacker(:manufacturer_id) { Equipment.fact_sql(:manufacturer_id) }

  # The manufacturer is a fact of the build too, so `manufacturerSlugIn` and
  # the `manufacturerName` sort look it up from the joined build rather than
  # through an association on the row.
  %i[slug name].each do |field|
    ransacker(:"manufacturer_#{field}") do
      Arel.sql("(SELECT manufacturers.#{field} FROM manufacturers WHERE manufacturers.id = #{Equipment.fact_sql(:manufacturer_id)})")
    end
  end

  def self.ransackable_attributes(_auth_object = nil)
    # Most of these are ransackers rather than columns now, and a ransacker that
    # is not whitelisted here is ignored -- ransack drops the condition without
    # a word. Removing a name from this list silently disables a filter.
    %w[
      id name slug sc_key equipment_type item_type sub_type weapon_class size grade
      slot hidden manufacturer_id range rate_of_fire storage damage_reduction
      radiation_protection g_force_tolerance volume alpha_damage dps store_image created_at updated_at
      manufacturer_slug manufacturer_name
    ] + ItemPriceConcern::RANSACKABLE_ATTRIBUTES
  end

  def self.ransackable_associations(_auth_object = nil)
    []
  end

  def self.ransackable_scopes(_auth_object = nil)
    ["sold_at_shop"]
  end

  # Joined rather than a plain where, because `hidden` now answers off the build.
  # `current_only` picks the join, and for the default it also narrows to the
  # catalogue: an inner join to the build we are on leaves out everything that
  # build does not describe, which is the work `current_version` did by hand.
  def self.visible(current_only = true, source = ::ScData::Source.current)
    with_facts(current_only, source).where(fact_sql(:hidden).eq(false))
  end

  def self.ordered_by_name
    visible.order(fact_sql(:name).asc)
  end

  # Read off the build table rather than through the rows: the builds we are on
  # *are* the current catalogue, so this needs neither the join nor
  # `current_version` and stays a single index scan.
  # See `Component.build_facet`: against the configured build alone every filter
  # empties while that build waits for its load.
  def self.build_facet(fact, source = ::ScData::Source.current)
    scope = EquipmentBuild.current(served_source(source)).where(hidden: false).where.not(fact => nil)
    scope = yield(scope) if block_given?

    scope.distinct.order(fact).pluck(fact)
  end

  def self.equipment_types
    build_facet(:equipment_type)
  end

  def self.type_filters
    equipment_types.map do |item|
      Filter.new(
        category: "equipment_type",
        label: fact_label(:equipment_type, item),
        value: item
      )
    end
  end

  # Read off the table rather than from WEAPON_CLASSES for the same reason the
  # column is a free string: a class a patch introduces has to reach the picker
  # without waiting on the constant being updated.
  def self.weapon_classes(narrowing = {})
    build_facet(:weapon_class) { |scope| narrowed(scope, narrowing) }
  end

  def self.weapon_class_filters(narrowing = {})
    weapon_classes(narrowing).map do |item|
      Filter.new(
        category: "weapon_class",
        label: fact_label(:weapon_class, item),
        value: item
      )
    end
  end

  # One vocabulary for a filter option and the payload's label beside the raw
  # value, so the chip a row shows and the option it filters by always read the
  # same. A value a patch introduces before anyone writes a label for it falls
  # back to the raw string, spaced and capitalised.
  def self.fact_label(fact, value)
    return if value.blank?

    value = value.to_s
    I18n.t("activerecord.attributes.equipment.#{fact.to_s.pluralize}.#{value.underscore}", default: value.underscore.titleize)
  end

  def self.sub_type_filters(narrowing = {})
    build_facet(:sub_type) { |scope| narrowed(scope, narrowing) }.map do |item|
      Filter.new(
        category: "sub_type",
        label: fact_label(:sub_type, item),
        value: item
      )
    end
  end

  # Every slot the enum knows when no type is asked for, which is what the admin
  # form edits against; only the slots those types fill when one is, so a picker
  # browsing armour offers no shirt and one browsing clothing no torso plate.
  def self.slot_filters(narrowing = {})
    values = if narrowing.compact_blank.present?
      build_facet(:slot) { |scope| narrowed(scope, narrowing) }
    else
      EquipmentBuild.slots.keys
    end

    values.map do |item|
      Filter.new(
        category: "slot",
        label: human_enum_name(:slot, item),
        value: item
      )
    end
  end

  # Narrowed like item types: each type runs its own scale -- weapons reach
  # size 5, armour stops at 3 -- so an unnarrowed list offers sizes that match
  # nothing once a type is picked. Ordered as strings, which is numeric order
  # while every size and grade is a single digit.
  def self.size_filters(narrowing = {})
    build_facet(:size) { |scope| narrowed(scope, narrowing) }.map do |item|
      Filter.new(
        category: "size",
        label: I18n.t("filter.equipment.size.label", value: item),
        value: item
      )
    end
  end

  def self.grade_filters(narrowing = {})
    build_facet(:grade) { |scope| narrowed(scope, narrowing) }.map do |item|
      Filter.new(
        category: "grade",
        label: I18n.t("filter.equipment.grade.label", value: item),
        value: item
      )
    end
  end

  # A picker that only offers weapons has no use for the ninety-odd types the
  # armour and clothing rows contribute, so the caller can narrow by the game's
  # own split before the types are collected.
  def self.item_types(narrowing = {})
    build_facet(:item_type) { |scope| narrowed(scope, narrowing) }
  end

  # The facts a picker is pinned to -- equipment type, sub type, slot, size --
  # so each facet offers only what the items it can show actually have.
  private_class_method def self.narrowed(scope, narrowing)
    narrowing.compact_blank.reduce(scope) { |narrowed, (fact, values)| narrowed.where(fact => values) }
  end

  def self.manufacturer_filters(narrowing = {})
    builds = narrowed(EquipmentBuild.current(served_source(::ScData::Source.current)).where(hidden: false), narrowing)

    Manufacturer.with_name
      .where(id: builds.select(:manufacturer_id))
      .order(name: :asc)
      .map(&:to_filter)
  end

  def self.item_type_filters(narrowing = {})
    item_types(narrowing).map do |item|
      Filter.new(
        category: "item_type",
        label: fact_label(:item_type, item),
        value: item
      )
    end
  end

  # An outfit holding this weapon would otherwise name a slot it no longer
  # carries, and refuse every save after.
  private def release_held_outfit_weapons
    held = outfit_items.where(slot: OutfitItem::WEAPON_SLOTS.keys).pluck(:outfit_id, :slot)

    held.each do |outfit_id, slot|
      Outfit.where(id: outfit_id, held_weapon: slot).update_all(held_weapon: nil)
    end
  end
end
