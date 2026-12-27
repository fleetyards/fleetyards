# frozen_string_literal: true

class Component < ApplicationRecord
  include HardpointParent
  include ActiveStorageVariants
  include AttachmentRansackers
  include ItemPriceConcern
  include SoldAtShop
  include KeyedSlug
  include ScDataVersioned
  include LoadoutFittable
  include ItemViews

  paginates_per 48
  max_paginates_per 240
  per_page_steps PageSizes.up_to(max_per_page)

  # One row per component, with the spec history kept as versions rather than as
  # a row per build. `version` is deliberately not tracked: it moves on every
  # import, and recording that would write a version per component per run for
  # nothing. Only a spec that actually changed is worth keeping.
  #
  # The associations are renamed because PaperTrail's default `version` reader
  # shadows this table's `version` column -- left alone, an update writes NULL
  # over the build a component was last seen in.
  attr_accessor :update_reason, :update_reason_description, :author_id

  # No `if:` guard, unlike the models versioned alongside this one: Component
  # already records loader changes and its history page shows them. This adds
  # the author the record never carried, nothing else.
  has_paper_trail on: %i[update],
    only: %i[
      name description size grade item_class component_sub_type
      component_type type_data durability power_connection heat_connection ammunition
      inventory_consumption tracking_signal manufacturer_id hidden
    ],
    version: :paper_trail_version,
    versions: {name: :paper_trail_versions},
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }

  # The tags an item carries and the tags it demands of the port it goes into.
  # A port and the item that fits it name a shared tag -- how the Eclipse's
  # ordnance port takes its own bomb racks and not the Gladiator's. Stored as a
  # serialised array, the way `Hardpoint#types` is.
  serialize :tags, type: Array, coder: JSON
  serialize :required_tags, type: Array, coder: JSON

  belongs_to :manufacturer, optional: true

  # What each build of the game says about this component. Written alongside the
  # columns for now, so reads can move over a catalogue at a time.
  has_many :builds, class_name: "ComponentBuild", dependent: :destroy
  has_many :cart_items, as: :item, dependent: :delete_all

  has_many :build_changes,
    class_name: "ComponentBuildChange",
    dependent: :destroy,
    inverse_of: :component
  # The build we are being served from, which is the configured one unless its
  # load has not run yet. `current` on its own means *exactly* the configured
  # build and has to keep meaning that -- `ScData::CheckJob` asks it whether the
  # new build has landed -- so the resolution happens here instead.
  #
  # Without it this association is empty for every row during that window, and
  # `retired?`, which is `build.blank?`, told every reader that everything in
  # the catalogue was no longer in the game.
  has_one :build, -> { current(::ScData::Source.current.served) }, class_name: "ComponentBuild", inverse_of: :component

  # The newest build of this environment that still describes the component,
  # which is what a record the export dropped falls back to. Without it a retired
  # component would read as nameless, and a hardpoint or a paint pointing at one
  # has to resolve to something.
  has_one :last_build,
    -> { newest },
    class_name: "ComponentBuild", inverse_of: :component

  # Whether the build we are on describes this component, rather than whether the
  # version string on the row still matches it. An exists check rather than a
  # join, so nothing fans out and `currentVersion=false` stays the plain table.
  #
  # Overrides ScDataVersioned for components only. Unlike equipment this scope is
  # reachable through ransack -- see `ransackable_scopes` -- which passes the flag
  # as its single argument, so the source stays a defaulted second parameter.
  scope :current_version, ->(flag = true, source = ::ScData::Source.current) {
    if ActiveModel::Type::Boolean.new.cast(flag)
      where(id: ComponentBuild.current(served_source(source)).select(:component_id))
    else
      all
    end
  }

  # Entries a reader could be shown. The game files carry a great many internal
  # ones -- `door_deadbolt_cuttable`, `controller_salvage_argo_moth_toolarm` --
  # that it never gave a display name because no player ever sees them, and the
  # slug is built from the name, so a nameless row has no detail page to reach
  # either. 3,020 of 7,274 on the current build, 42% of the catalogue.
  #
  # Not `hidden`, which is the game's own flag and a different question: 2,501
  # of the nameless are not hidden, and 819 hidden components are named.
  scope :named, -> { where.not(name: [nil, ""]) }

  # Ship internals rather than loadout parts. A door or a subsystem controller
  # is fitted by the shipwright, never by the player, so neither belongs in a
  # catalogue somebody browses to kit a ship out -- and between them they were
  # 1,063 of the 4,254 named components, 25% of it.
  #
  # A list rather than a rule because the data carries no flag for it: `hidden`
  # is the game's own and marks something else, and `type_data` is no guide
  # either -- 99% of seats carry it and 0% of weapon mounts do.
  # `seat` is 249 cockpit status displays, 21 beds and one stray turret -- the
  # manned turrets themselves are `turret`, 120 of the 121 there are, so this
  # does not touch them. `unknown` is what the loader falls back to when the
  # files name no category, and reads as caps, scoops and deck plates.
  CATALOGUE_EXCLUDED_CATEGORIES = %w[doors controller seat unknown].freeze

  # The one controller a player does fit: a flight blade is bought in a shop and
  # swapped in to retune a ship's handling. Shield, missile and weapon
  # controllers stay internals.
  CATALOGUED_CONTROLLER_TYPES = %w[FlightController].freeze

  # A gun a crew member fires by hand out of a door, and the mount that holds
  # it. Both are fixed to the ship, and the gun carries the name of the one a
  # player does buy.
  DOOR_GUN_MOUNT_TYPE = "WeaponMount"
  DOOR_GUN_KEY = /_mounted_s\d/

  # Who aims a turret or gimbal, as the parser reads it off the mount. A mount
  # carrying none of these is aimed by whoever aims what it sits on -- the
  # pilot, for a gimbal on the hull.
  TURRET_CONTROLS = %w[manned remote pds].freeze

  # Whether a shield controller runs the ship's shield as one bubble or as
  # four faces that can trade strength.
  SHIELD_FACE_TYPES = %w[bubble quadrant].freeze
  # A countermeasure is a decoy (a flare that draws a seeker off) or noise (a
  # cloud that blinds it), as the parser reads it off the launcher's ammo.
  COUNTERMEASURE_KINDS = %w[decoy noise].freeze

  # What the public catalogue lists. `with_facts` has to be applied by the
  # caller -- the category is read off the joined build.
  #
  # The null arm is not decoration. `NOT IN` is null-unsafe: an uncategorised
  # component compares NULL rather than true and drops out of a list that was
  # only ever meant to lose two categories. Nothing on the current build has a
  # null category, which is exactly why this would have gone unnoticed here and
  # emptied a list somewhere else.
  scope :catalogued, -> {
    category = fact_sql(:category)
    flight_blade = category.eq("controller").and(fact_sql(:component_type).in(CATALOGUED_CONTROLLER_TYPES))

    named.where(
      category.not_in(CATALOGUE_EXCLUDED_CATEGORIES).or(category.eq(nil)).or(flight_blade)
    ).without_door_guns
  }

  scope :without_door_guns, -> {
    type = fact_sql(:component_type)

    where(type.not_eq(DOOR_GUN_MOUNT_TYPE).or(type.eq(nil)))
      .where("components.sc_key IS NULL OR components.sc_key !~ ?", DOOR_GUN_KEY.source)
  }

  def self.door_gun?(sc_key, component_type)
    component_type == DOOR_GUN_MOUNT_TYPE || DOOR_GUN_KEY.match?(sc_key.to_s)
  end

  # The build a filter resolves against, joined as `component_facts`. Two shapes
  # behind one alias, so a ransacker stays a single static expression either way.
  #
  # This one is the catalogue we are on, and an inner join to it *is*
  # `current_version`: a row the build describes has a build row, and a row it
  # does not describe is not in the catalogue. So no column fallback is needed
  # here -- and leaving it out is what keeps the filter on an indexed column.
  #
  # `COALESCE(build, column)` spans two tables, so no index applies and every row
  # has to be touched. Measured on equipment when this was first built the wrong
  # way: 5.18ms against 0.13ms, an index scan turning into a seq scan. Components
  # are eight thousand rows against equipment's five, so the same mistake costs
  # more here.
  def self.current_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      INNER JOIN component_builds AS component_facts
        ON component_facts.component_id = components.id
       AND component_facts.environment = ?
       AND component_facts.version = ?
    SQL
  end

  # Everything: rows only an older build describes, and rows no load ever did.
  # The fallback is unavoidable here, so it is folded into the subquery rather
  # than into each condition -- the ransackers stay identical, and the cost lands
  # only on this path, which is `currentVersion=false` and the admin list.
  def self.all_facts_join(source)
    facts = ComponentBuild::FILTERABLE.map { |fact| "COALESCE(b.#{fact}, c.#{fact}) AS #{fact}" }.join(", ")

    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      LEFT JOIN (
        SELECT c.id AS component_id, #{facts}
        FROM components c
        LEFT JOIN (
          SELECT DISTINCT ON (component_id) *
          FROM component_builds
          WHERE environment = ?
          ORDER BY component_id, (version = ?) DESC, created_at DESC
        ) b ON b.component_id = c.id
      ) AS component_facts ON component_facts.component_id = components.id
    SQL
  end

  # One fact, off whichever build the join supplied. Referencing the alias
  # without `with_facts` raises rather than returning the wrong rows, which is
  # the failure mode to want here -- ransack drops a condition it cannot place
  # without saying a word.
  def self.fact_sql(fact)
    Arel.sql("component_facts.#{fact}")
  end

  # Whether this is an entry the catalogue lists -- the row form of `catalogued`,
  # said out loud in the API because the ship's hardpoint list has to agree with
  # it: a part it linked to a page the catalogue does not carry would be a way
  # into something we have decided not to show.
  #
  # Derived from the same constant rather than restated, so the list and the
  # links cannot drift apart.
  def catalogued?
    return false if name.blank? || self.class.door_gun?(sc_key, component_type)
    return CATALOGUED_CONTROLLER_TYPES.include?(component_type) if category == "controller"

    CATALOGUE_EXCLUDED_CATEGORIES.exclude?(category)
  end

  TEMPERATURE_KEYS = %w[
    min_cooling_temperature
    overheat_temperature overheat_warning_temperature overheat_recovery_temperature
    misfire_min_temperature misfire_max_temperature
    ir_start_temperature ir_per_kelvin
  ].freeze

  MISFIRE_KEYS = %w[heat distortion damage wear min_window max_window].freeze

  # The item's temperature model, in kelvin, and the levels at which it starts
  # to misfire. `heat_connection` is named for the heat block the game dropped
  # in 4.10 and now holds these two instead; read key by key because a row no
  # load has reached since still carries the old dump, whose keys mean nothing
  # here.
  def temperature
    thermal_section("temperature", TEMPERATURE_KEYS)
  end

  def misfire
    thermal_section("misfire", MISFIRE_KEYS)
  end

  # Read off the build alone whenever there is one. The load writes nil on
  # purpose for an item whose model is switched off, and the read-through
  # reader would take that nil as "not recorded" and answer from the column --
  # which holds whatever the last load of any environment wrote, so a PTU
  # build with the model off would show live's.
  private def thermal_section(section, keys)
    stored = facts ? facts.heat_connection : read_attribute(:heat_connection)
    return {} unless stored.is_a?(Hash)

    values = stored.stringify_keys[section]
    return {} unless values.is_a?(Hash)

    values.stringify_keys.slice(*keys).compact
  end

  SCU_SIDE = 1.25

  # How far over a whole cell an item may reach and still be held by it.
  GRID_TOLERANCE = 0.1

  # What an item nobody measured takes up on a cargo grid: the cells of the
  # smallest container its volume fits in, length first and height last.
  CONTAINER_CELLS = {
    1 => [1, 1, 1], 2 => [2, 1, 1], 4 => [2, 2, 1], 8 => [2, 2, 2],
    16 => [4, 2, 2], 24 => [6, 2, 2], 32 => [8, 2, 2]
  }.freeze

  # The cells it takes up on a cargo grid, or nil where the game does not say.
  # Its measured box goes first: the volume is made up for most ordnance, a ten
  # metre torpedo counting a seventh of an SCU.
  def grid_cells
    x, y, z = measured_cells || container_cells
    return unless x

    {x:, y:, z:}
  end

  # The frame it stands in on a cargo grid, once that has a model.
  def grid_frame
    frame = CargoFrame.find_by(sc_key: cargo_frame) if cargo_frame

    frame if frame&.holo_textured&.attached?
  end

  private def measured_cells
    sides = cargo_dimensions.to_h.values_at("x", "y", "z").map(&:to_f)
    return unless sides.all?(&:positive?)

    width, depth, height = sides.map { |side| [((side - GRID_TOLERANCE) / SCU_SIDE).round(3).ceil, 1].max }
    [*[width, depth].sort.reverse, height]
  end

  private def container_cells
    volume = cargo_volume
    return unless volume

    size = CONTAINER_CELLS.keys.find { |scu| scu >= volume }
    size ? CONTAINER_CELLS[size] : [(volume / 4).ceil, 2, 2]
  end

  # What it takes up in a hold, in SCU: the volume the game gives it, or else
  # the cells its measured box stands on. Most parts carry no volume at all,
  # and an inventory left them out of its 3D view as though nothing knew their
  # size.
  def hold_volume
    cargo_volume || measured_cells&.reduce(:*)&.to_f
  end

  # In SCU. One microSCU is what the game leaves on an item nobody measured.
  def cargo_volume
    micro_scu = inventory_consumption.try(:[], "micro_scu").to_f

    micro_scu / 1_000_000 if micro_scu > 1.0
  end

  # Not in the build we are on. Said out loud in the API, which until now offered
  # a component the export had dropped as though it were current.
  def retired?
    build.blank?
  end

  # The build we are on, or the last one that described the component.
  def facts
    build || last_build
  end

  # An admin correction is a correction to the build we are on, so it has to
  # reach the build as well as the row.
  #
  # The next load overwrites it, and that is the point: the game files hold what
  # is actually in the game, so a wrong value here is a parser bug and the fix
  # belongs in the parser. Nothing is curated on components the way Model splits
  # its `rsi_*` columns from the ones a person maintains.
  def update_with_facts(attributes)
    transaction do
      return false unless update(attributes)

      facts_attributes = attributes.to_h.symbolize_keys.slice(*ComponentBuild::FACTS)

      # Reloaded rather than read off the association: validating the row above
      # consults a fact reader, which caches whatever the build was at that
      # moment -- a nil, for a row whose build is written afterwards.
      reload_build&.update!(facts_attributes) if facts_attributes.present?

      true
    end
  end

  # Read through the build, falling back to the column. The column still answers
  # for a component no load has given a build -- an admin can create one by hand.
  # `description` is handled on its own below -- defining it here and again
  # afterwards would replace this reader rather than wrap it, and the column it
  # then fell back to is the one the old normaliser mangled.
  (ComponentBuild::READ_THROUGH - [:description]).each do |fact|
    define_method(fact) do
      value = facts&.public_send(fact)

      value.nil? ? super() : value
    end
  end

  # Reads through like the rest, then strips the metadata block the export
  # prefixes the prose with -- "Item Type: Quantum Drive\nManufacturer: ...".
  # Normalising only on save left every row loaded before that change still
  # serving the preamble; doing it here fixes what is already stored too, and is
  # idempotent for a value the save path has already cleaned.
  def description
    value = facts&.description
    value = super if value.nil?

    self.class.split_description(value).first
  end

  has_many :model_paints, dependent: :nullify

  has_many :hardpoints, as: :parent, dependent: :destroy, autosave: true
  has_many :hardpoint_loadouts, class_name: "Hardpoint", dependent: :nullify

  before_save :update_slugs
  before_save :extract_data_from_description

  # Kept apart from store_image, which is curated -- an admin upload or what the
  # hangar sync brought in. A load owns the icon and nothing else, so it can
  # rewrite artwork on every build without ever touching the curated picture.
  has_one_attached :icon
  has_one_attached :store_image
  ransack_attachment :store_image

  # A module's hull: its holo with the parts on its own ports left out, and
  # where those ports and its cargo grids and doors are, as for a ship.
  has_one_attached :holo_hull
  has_one :hardpoint_transforms_record, class_name: "ComponentHardpointTransforms", dependent: :delete, autosave: true

  def hardpoint_transforms
    hardpoint_transforms_record&.data
  end

  def hardpoint_transforms=(data)
    (hardpoint_transforms_record || build_hardpoint_transforms_record).data = data
  end

  def holo_doors
    hardpoint_transforms_record&.doors
  end

  def holo_doors=(doors)
    (hardpoint_transforms_record || build_hardpoint_transforms_record).doors = doors
  end

  # jsonb, not a YAML string: every metric a component has lives in here,
  # and as text none of it could be filtered, sorted or indexed on. The
  # type keeps indifferent access, which the readers already assume.
  attribute :type_data, Types::IndifferentJson.new
  serialize :durability, coder: YAML
  serialize :power_connection, coder: YAML
  serialize :heat_connection, coder: YAML
  serialize :ammunition, coder: YAML
  serialize :inventory_consumption, coder: YAML

  # The metrics worth ordering a catalogue by, and the `type_data` key each one
  # lives under. Read off the component's own column rather than the joined
  # build: the loader writes both, so for a current component they agree, and
  # for a retired one the column still holds the last figures anyone measured.
  # The fallback join carries only `FILTERABLE`, which leaves `type_data` out,
  # so reading the build here would break `currentVersion=false`.
  #
  # Every value is a number in the export; `::numeric` is what makes Postgres
  # order them as such rather than as text, where "9" outranks "10".
  METRICS = {
    "maxHealth" => "max_health",
    "maxRegen" => "max_regen",
    "jumpRange" => "jump_range",
    "driveSpeed" => "drive_speed",
    "coolingRate" => "cooling_rate",
    "powerBase" => "power_base",
    "health" => "health",
    "thrustCapacity" => "thrust_capacity"
  }.freeze

  DEFAULT_SORTING_PARAMS = ["name asc", "created_at asc"]

  # Grade sorts off the joined build like every other fact. The metrics reach
  # inside `type_data`, which only became sortable when it stopped being a YAML
  # string -- "shields by max health" is the question a catalogue exists to
  # answer, and until now no amount of paging could ask it.
  #
  # `size` is deliberately absent. The column is a string holding "10" and "12"
  # beside "M" and "S", so ordering it puts 10 and 12 ahead of 2 -- and a sort
  # that reads as broken is worse than one not offered. It needs a numeric
  # ransacker of its own, which would change what `size_eq` matches.
  #
  # The three added for the catalogue table are the columns a reader can see:
  # `category` and `componentSubType` are facts like grade, and
  # `manufacturerName` sorts through the association ransack already allows.
  # Each name is the one whose `underscore` is the ransackable attribute --
  # `componentSubType`, not `subType`, which would resolve to nothing and be
  # dropped without a word.
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc",
    "grade asc", "grade desc",
    "category asc", "category desc",
    "sizeOrder asc", "sizeOrder desc",
    "componentSubType asc", "componentSubType desc",
    "manufacturerName asc", "manufacturerName desc",
    "createdAt asc", "createdAt desc"
  ] + METRICS.keys.flat_map { |metric| ["#{metric} asc", "#{metric} desc"] }

  def self.ordered_by_name
    order(name: :asc)
  end

  enum :item_class,
    {stealth: 0, civilian: 1, industrial: 2, military: 3, competition: 4}

  enum :tracking_signal,
    {infrared: 0, cross_section: 1, electromagnetic: 2}

  # `type` is what makes a comparison boolean rather than string-wise, the same
  # reason ItemPriceConcern passes it.
  FACT_RANSACK_TYPES = {hidden: :boolean}.freeze

  # Filtering and sorting read the build. Each of these shadows a real column of
  # the same name -- a ransacker wins over a column -- so every query parameter
  # keeps working untouched, with no API or frontend change.
  (ComponentBuild::FILTERABLE - %i[item_class tracking_signal]).each do |fact|
    ransacker(fact, type: FACT_RANSACK_TYPES[fact]) { Component.fact_sql(fact) }
  end

  # One ransacker per metric, so `q[sorts]=maxHealth desc` and
  # `q[maxHealth_gteq]=1000` both resolve. Only possible since `type_data`
  # stopped being a YAML string -- as text no SQL could reach a figure inside it.
  METRICS.each do |name, key|
    ransacker(name.underscore.to_sym, type: :float) do
      Arel.sql("(components.type_data ->> #{connection.quote(key)})::numeric")
    end
  end

  # Sort only, and numeric. `size` itself stays a string ransacker so `size_eq`
  # keeps matching exactly what it always matched -- which is why this is a name
  # of its own rather than a change to that one.
  #
  # Guarded rather than cast outright: every size any component build has ever
  # carried is digits ("0" to "12", twelve of them), but a `::integer` on a
  # column that is a string by type would take the endpoint down the first time
  # the game shipped an "M", and sorting that to the end is the better failure.
  ransacker :size_order, type: :integer do
    Arel.sql("CASE WHEN #{fact_sql(:size)} ~ '^[0-9]+$' THEN (#{fact_sql(:size)})::integer END")
  end

  # The two enums keep their formatters, which turn the name a client sends into
  # the integer the column stores.
  ransacker :item_class, formatter: proc { |v| Component.item_classes[v] } do
    Component.fact_sql(:item_class)
  end

  ransacker :tracking_signal, formatter: proc { |v| Component.tracking_signals[v] } do
    Component.fact_sql(:tracking_signal)
  end

  # What players call a part where the game calls it something else, keyed by
  # a fragment of the game's key. Searched alongside the name and never shown:
  # to most people asking for one, an ore pod is a mining bag.
  SEARCH_ALIASES = {"mining_pod" => "mining bag"}.freeze

  # One CASE per alias, so a key several fragments match carries all of them.
  # `strpos` rather than LIKE: the fragments are full of underscores.
  ransacker :search_name do
    aliases = SEARCH_ALIASES.map { |fragment, words|
      "CASE WHEN strpos(components.sc_key, #{connection.quote(fragment)}) > 0 THEN #{connection.quote(words)} END"
    }

    Arel.sql("concat_ws(' ', #{[fact_sql(:name), *aliases].join(", ")})")
  end

  def self.ransackable_attributes(auth_object = nil)
    [
      "ammunition", "category", "component_sub_type", "component_type",
      "created_at", "description", "durability", "grade",
      "heat_connection", "hidden", "id", "id_value", "item_class", "manufacturer_id", "name",
      "power_connection", "search_name", "size", "slug", "store_image", "tracking_signal",
      "type_data", "updated_at", "version"
    ] + ItemPriceConcern::RANSACKABLE_ATTRIBUTES + METRICS.keys.map(&:underscore) +
      # Sort-only, but it has to be listed all the same: ransack drops a sort on
      # anything absent from here without a word, so the column just comes back
      # in whatever order the planner chose.
      ["size_order"]
  end

  # `shop_commodities` was listed here long after the association was removed,
  # so any filter naming it raised rather than matching nothing.
  def self.ransackable_associations(auth_object = nil)
    ["manufacturer"]
  end

  def self.ransackable_scopes(auth_object = nil)
    ["current_version", "sold_at_shop"]
  end

  # Read off the build table rather than through the rows: the builds we are on
  # *are* the current catalogue, so this needs neither the join nor
  # `current_version` and stays a single index scan.
  # `served_source` for the same reason the catalogue uses it: read against the
  # configured build alone, every filter came back empty while that build waited
  # for its load -- an empty category select over a list that was answering
  # perfectly well from the patch behind.
  def self.build_facet(fact, source = ::ScData::Source.current)
    scope = ComponentBuild.current(served_source(source)).where.not(fact => nil)
    scope = yield(scope) if block_given?

    scope.distinct.pluck(fact).compact_blank.sort
  end

  # Taken off the catalogue rather than off the build, so the filter offers
  # exactly what it can select. Read from the build it listed categories the
  # list does not carry: the four `CATALOGUE_EXCLUDED_CATEGORIES`, and another
  # three -- batteries, scanners, salvagemunching -- whose every component the
  # game left unnamed. Seven dead options out of thirty-four.
  def self.catalogue_facet(fact, source = ::ScData::Source.current)
    scope = with_facts(true, source).catalogued
    scope = yield(scope) if block_given?

    scope.distinct.pluck(fact_sql(fact)).compact_blank.sort
  end

  def self.categories(source = ::ScData::Source.current)
    catalogue_facet(:category, source)
  end

  # Hidden components are left out: a sub type only they carry would be offered
  # and list nothing, since every caller asks for the visible ones.
  def self.sub_types(category: nil, source: ::ScData::Source.current)
    catalogue_facet(:component_sub_type, source) do |scope|
      scope = scope.where(fact_sql(:hidden).eq(false).or(fact_sql(:hidden).eq(nil)))
      category.present? ? scope.where(fact_sql(:category).eq(category)) : scope
    end
  end

  def self.sizes(categories: nil, source: ::ScData::Source.current)
    numeric_sort(catalogue_facet(:size, source) { |scope| of_categories(scope, categories) })
  end

  def self.grades(categories: nil, source: ::ScData::Source.current)
    numeric_sort(catalogue_facet(:grade, source) { |scope| of_categories(scope, categories) })
  end

  # Sizes and grades are digit strings, so a plain sort would put 10 ahead of
  # 2; anything that is not a number goes last.
  private_class_method def self.numeric_sort(values)
    values.sort_by { |value| value.match?(/\A\d+\z/) ? [0, value.to_i, value] : [1, 0, value] }
  end

  # Needs the facts join `catalogue_facet` sets up, so it stays in here.
  private_class_method def self.of_categories(scope, categories)
    categories.present? ? scope.where(fact_sql(:category).in(categories)) : scope
  end

  # Categories and sub types come straight out of the game files, so a patch can
  # introduce values we have no label for yet — fall back to the raw value
  # instead of rendering a translation-missing string into the API.
  # `catalogue_items` first: the catalogue carries only the flight blades of the
  # controller category, while the stats chart counts every controller.
  def self.category_filters(categories = Component.categories)
    categories.map do |item|
      Filter.new(
        category: "category",
        label: I18n.t(
          "filter.component.category.catalogue_items.#{item}",
          default: [:"filter.component.category.items.#{item}", item.titleize]
        ),
        value: item
      )
    end
  end

  def self.size_filters(categories: nil)
    Component.sizes(categories:).map do |item|
      Filter.new(
        category: "size",
        label: I18n.t("filter.component.size.label", value: item),
        value: item
      )
    end
  end

  # Labelled by the letter the game shows, the same one a component's own
  # `gradeLabel` carries, while the value stays the stored digit.
  def self.grade_filters(categories: nil)
    Component.grades(categories:).map do |item|
      Filter.new(
        category: "grade",
        label: I18n.t("filter.component.grade.label", value: grade_letter(item) || item),
        value: item
      )
    end
  end

  def self.grade_letter(grade)
    return if grade.blank?
    return if grade.to_i > 4 || grade.to_i < 1

    grade.to_s.tr("1234", "ABCD")
  end

  def self.sub_type_filters(category: nil)
    Component.sub_types(category: category).map do |item|
      Filter.new(
        category: "sub_type",
        label: I18n.t("filter.component.sub_type.items.#{item.underscore}", default: item.underscore.titleize),
        value: item
      )
    end
  end

  # The export prefixes a component's prose with a metadata block -- "Item Type",
  # "Manufacturer", "Size", "Grade", "Class" -- separated from it by a blank
  # line, and escapes its newlines as a literal backslash-n. Returns the prose
  # and that block, either of which can be absent.
  def self.split_description(value)
    return [nil, nil] if value.blank?

    text = value.gsub("\\n", "\n")
    head, rest = text.split("\n\n", 2)

    # Only a head that is actually the export's block counts as one. Taking the
    # first segment on faith discarded the opening paragraph of any ordinary
    # multi-paragraph description -- and the save callbacks then stored the
    # truncation, so the text was gone for good.
    prose, data = metadata_block?(head) ? [rest, head] : [text, nil]

    # Runs of whitespace collapse to one space -- the export wraps a paragraph
    # across lines.
    [prose&.gsub(/\s+/, " ")&.strip.presence, data]
  end

  # A head is the export's block when every line reads as a short "Key: value"
  # pair. Length is what separates one from prose: a metadata value is a size, a
  # grade or a measurement, while a paragraph that happens to open with a colon
  # ("Warning: do not ...") runs long.
  #
  # Keyed on shape rather than a list of known keys -- the blocks carry far more
  # than "Item Type" and "Manufacturer" ("Capacity", "Max Angle", "Full Strength
  # Distance"), and a list would publish every unlisted one as prose.
  # `[[:space:]]` rather than `\s`: the export separates a key from its value
  # with a non-breaking space often enough to matter -- "Class:\u00A0Competition"
  # -- and `\s` does not match one, so the block failed on its last line and the
  # whole thing published as prose.
  METADATA_LINE = /\A[A-Z][A-Za-z ]{0,40}:[[:space:]]\S/
  METADATA_LINE_MAX = 60

  def self.metadata_block?(head)
    return false if head.blank?

    lines = head.split("\n").map(&:strip).reject(&:empty?)
    return false if lines.empty?

    lines.all? { |line| line.length <= METADATA_LINE_MAX && line.match?(METADATA_LINE) }
  end

  def extract_data_from_description
    return if description.blank?

    cleaned_description, data = self.class.split_description(description)

    self.description = cleaned_description

    return if data.blank?

    data.split("\n").each do |line|
      key, value = line.split(":", 2)

      case key.strip
      when "Class"
        self.item_class = value.gsub(/[[:space:]]+/, "").downcase
      end
    end
  end

  def grade_label
    Component.grade_letter(grade)
  end

  def item_class_label
    Component.human_enum_name(:item_class, item_class)
  end

  def tracking_signal_label
    Component.human_enum_name(:tracking_signal, tracking_signal)
  end
end
