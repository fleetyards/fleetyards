class Hardpoint < ApplicationRecord
  include HardpointParent

  paginates_per 24

  GAME_FILE_CATEGORIES = %w[thrusters].freeze

  SHIP_MATRIX_CATEGORIES = %w[
    radar computers fuel_intakes
  ].freeze

  # The column is a string holding what an array serialised into it, which the
  # API has always declared -- and the generated client has always typed -- as
  # an array of strings. Read back as one, so the two agree. Every value ever
  # written is already valid JSON, so nothing needs rewriting.
  serialize :types, type: Array, coder: JSON
  # The sub types a port restricts a type to, `{"WeaponGun" => ["Gun"]}`; a
  # type it does not name takes any of them.
  serialize :sub_types, type: Hash, coder: JSON

  # What the port carries, what it demands of whatever is put in it, and whether
  # it may be changed at all. Same storage as `types` above.
  serialize :port_tags, type: Array, coder: JSON
  serialize :required_tags, type: Array, coder: JSON
  serialize :flags, type: Array, coder: JSON

  belongs_to :parent, polymorphic: true, touch: true
  belongs_to :component, optional: true
  has_many :hardpoints, as: :parent, dependent: :destroy, autosave: true
  has_many :model_positions, dependent: :nullify

  # What each build of the game says about this slot. Written alongside the
  # columns for now, so the reads can move over in their own step -- and only
  # for `game_files` slots, since the matrix comes from no build.
  has_many :builds, class_name: "HardpointBuild", dependent: :destroy
  has_one :build, -> { current }, class_name: "HardpointBuild", inverse_of: :hardpoint

  # What rendering a slot reads: its component, from the build row or from the
  # slot itself for a matrix slot, with that component's prices and shops.
  RENDERED_COMPONENT = [
    :build,
    ItemViews::DISPLAY_IMAGE_PRELOAD,
    {manufacturer: {logo_attachment: :blob, icon_attachment: :blob}},
    {item_prices: {shop: {location: [:build, :last_build, :parent]}}}
  ].freeze

  RENDERED = {
    component: RENDERED_COMPONENT,
    build: {component: RENDERED_COMPONENT}
  }.freeze

  enum :source,
    {ship_matrix: 0, game_files: 1}

  # The slots a build describes: the game-files ones carrying a row for it, plus
  # everything that is not game-files at all -- the matrix half, which comes from
  # no build and whose facts live only on the row, and the handful of rows whose
  # `source` is null. `IS DISTINCT FROM` rather than `= :matrix` so a null is on
  # the unfiltered side: only the half that carries build rows is narrowed by
  # them, and 5 module slots have no source at all.
  #
  # And -- the third clause -- everything, while this environment has no build
  # rows at all. That is the window between the build table shipping and the
  # backfill task running: without it, deploying the build-resolved reads before
  # that task drops all 22,561 game-file slots out of
  # `/models/{slug}/hardpoints` at once and leaves only the 4,974 matrix ones,
  # which for most ships is nothing.
  #
  # Deliberately asked of the environment rather than of the slot. "This slot has
  # no build row" looks like the same thing and is not: retiring a slot *deletes*
  # its row for that build, and `prune_builds` later drops the older ones, so a
  # slot that left the game four builds ago would run out of rows and read as
  # never-described -- quietly reappearing in the API. Asked of the environment,
  # the clause stops applying the moment anything is loaded and never applies
  # again.
  #
  # It is also uncorrelated, so Postgres evaluates it once per query rather than
  # once per row, and `EXISTS` keeps all three clauses one predicate over
  # indexed columns instead of an `.or` of three relations.
  # Named placeholders because `:environment` is asked twice, and a constant
  # because a heredoc has to open on the line it is used from.
  IN_BUILD_SQL = <<~SQL.squish
    hardpoints.source IS DISTINCT FROM :game_files
    OR EXISTS (
      SELECT 1 FROM hardpoint_builds
       WHERE hardpoint_builds.hardpoint_id = hardpoints.id
         AND hardpoint_builds.environment = :environment
         AND hardpoint_builds.version = :version
    )
    OR NOT EXISTS (
      SELECT 1 FROM hardpoint_builds WHERE hardpoint_builds.environment = :environment
    )
  SQL

  # The served build, not the configured one: a ship's whole game-files view is
  # gated on this, so reading it strictly emptied every loadout on the site
  # while the catalogues beside it answered from the patch behind. 65 slots on a
  # 100i, and "No Hardpoints found".
  scope :in_build, ->(source = ::ScData::Source.current.served_for(HardpointBuild)) {
    where(
      sanitize_sql_array([
        IN_BUILD_SQL,
        {game_files: sources[:game_files], environment: source.environment, version: source.version}
      ])
    )
  }

  # Named constants rather than inline maps, because `HardpointBuild` declares
  # the same two: `group` and `category` are derived from the installed
  # component, so they move to the build row, and a build holding `40` has to
  # read as `weapons` there as well. Two copies of a 30-entry map is one copy
  # too many.
  GROUPS = {
    avionic: 0, system: 1, propulsion: 2, thruster: 3, weapon: 4, defense: 5, auxiliary: 6,
    seat: 7, relay: 8,
    other: 9,
    external_fuel_tank: 10,
    refuel_boom: 11,
    ore_pod: 12,
    module: 13,
    salvage: 14,
    mining: 15,
    salvage_storage: 16,
    unknown: 99
  }.freeze

  CATEGORIES = {
    radar: 1, computers: 2, scanners: 3,
    powerplant: 10, cooler: 11, shieldgenerator: 12, module: 13, salvagefillerstation: 14,
    fueltanks: 20, fuel_intakes: 21, quantumdrive: 22, jumpdrive: 23, external_fuel_tanks: 24,
    refuel_boom: 25,
    main_thrusters: 30, retro_thrusters: 31, vtol_thrusters: 32, maneuvering_thrusters: 33,
    bombs: 39,
    weapons: 40, weapon_mounts: 41, turret: 42, missile_racks: 43, bombcompartments: 44,
    quantumenforcementdevice: 45, emp: 46, salvagemunching: 47, salvage_storage: 48, missiles: 49,
    armor: 50, countermeasures: 51,
    selfdestruct: 60, lifesupport: 61, batteries: 62, utility: 63, ore_pods: 64,
    mining_lasers: 65, mining_modules: 66, salvage_heads: 67, salvage_modules: 68, tractor_beams: 69,
    seat: 70,
    relay: 80,
    paints: 90, doors: 91, cargogrid: 92, inventory: 93, controller: 94, bodykit: 95,
    unknown: 999
  }.freeze

  # What a part does, where the game files file it under something broader: a
  # component's own category calls a mining laser, a tractor beam and a missile
  # "weapons", and a salvage head "utility".
  TYPE_CATEGORIES = {
    "Missile" => :missiles,
    "Bomb" => :bombs,
    "WeaponMining" => :mining_lasers,
    "MiningModifier" => :mining_modules,
    "SalvageHead" => :salvage_heads,
    "SalvageModifier" => :salvage_modules,
    "TractorBeam" => :tractor_beams,
    "TowingBeam" => :tractor_beams
  }.freeze

  TYPE_GROUPS = {
    "WeaponMining" => :mining,
    "MiningModifier" => :mining,
    "SalvageHead" => :salvage,
    "SalvageModifier" => :salvage,
    "TractorBeam" => :auxiliary,
    "TowingBeam" => :auxiliary
  }.freeze

  # What a mount is filed by when it carries it. The salvage field parts only
  # count there: the Moth's tool arm holds the disintegration intake and no
  # head, while an intake on the hull is internal and stays out of the list.
  CARRIED_GROUPS = TYPE_GROUPS.merge(
    "SalvageFieldEmitter" => :salvage,
    "SalvageFieldSupporter" => :salvage
  ).freeze

  enum :group, GROUPS, suffix: true

  enum :category, CATEGORIES, suffix: true

  # What the build in force says about this slot, or the row itself when no build
  # describes it -- which is the whole matrix half.
  #
  # An object to read from rather than reader overrides in the style of Component
  # and Equipment, and for a reason particular to this table: Hardpoint derives
  # `group`, `category` and `group_key` in a `before_validation`, and the enum
  # predicates those derivations use read the *attribute* rather than the reader.
  # Measured -- with `group` overridden to "weapon" over a stored `thruster`,
  # `thruster_group?` still answers true. An override would leave
  # `hardpoint.group` and `hardpoint.thruster_group?` disagreeing, and
  # `group_keys` reads both.
  #
  # Read through entirely rather than field by field: a build row's nil is an
  # answer, not a gap. An empty port in this build has to read as empty instead
  # of falling through to whatever the column last held.
  def facts
    build || self
  end

  # Not in the build we are on -- a port the loadout no longer has. Only ever
  # true for the game-files half; a matrix slot answers to no build.
  #
  def retired?
    game_files? && build.blank?
  end

  def self.ransackable_attributes(auth_object = nil)
    ["category", "component_id", "created_at", "group", "id", "parent_id", "parent_type",
      "sc_name", "source", "updated_at"]
  end

  def self.ransackable_associations(auth_object = nil)
    ["component", "hardpoints", "parent"]
  end

  before_validation :set_group, :set_category, :set_group_key

  def set_group
    return if group.present? && source == "ship_matrix"

    self.group = case component&.category
    when "thrusters"
      :thruster
    when "seat"
      :seat
    when "utility" # , "salvagemunching"
      :auxiliary
    when "armor", "countermeasures"
      :defense
    when "radar", "computers", "scanners"
      :avionic
    when "powerplant", "cooler", "shieldgenerator", "lifesupport"
      :system
    when "turret", "weapon_mounts", "weapons", "missile_racks", "bombcompartments",
      "quantumenforcementdevice"
      :weapon
    when "fueltanks", "fuel_intakes", "quantumdrive"
      :propulsion
    when "cargogrid", "bodykit"
      :other
    when "module"
      :module
    when "salvagefillerstation"
      :salvage_storage
    when "relay", "batteries"
      :relay
    else
      :unknown
    end

    if TYPE_GROUPS.key?(filed_type)
      self.group = TYPE_GROUPS[filed_type]
    elsif (carried = payload_group)
      self.group = carried
    end

    if component&.component_type == "ExternalFuelTank"
      self.group = :external_fuel_tank
    end

    if component&.category == "refuel_boom" || %w[DockingCollar ToolArm].include?(component&.component_type) && sc_name&.include?("refuel")
      self.group = :auxiliary
    end

    if sc_name&.start_with?("hardpoint_engineering", "hardpoint_engineeringscreen")
      self.group = :seat
    end

    if ore_pod?
      self.group = :ore_pod
    end

    # What a salvage ship holds apart from what it salvages with, as ore pods
    # are apart from the mining lasers: the scraped material's tank, and the
    # stations that pack it into crates.
    if component&.component_type == "SalvageInternalStorage"
      self.group = :salvage_storage
    end

    if sc_name&.start_with?("hardpoint_relay_")
      self.group = :relay
    end
  end

  def set_category
    return if category.present? && source == "ship_matrix"

    self.category = if thruster_group?
      case component&.type_data&.dig(:thruster_class)
      when "main", "aux"
        :main_thrusters
      when "retro"
        :retro_thrusters
      when "vtol"
        :vtol_thrusters
      else
        :maneuvering_thrusters
      end
    elsif sc_name&.start_with?("hardpoint_engineeringscreen")
      :seat
    elsif ore_pod?
      :ore_pods
    # Most hulls leave their paint slots empty in the game files, and an empty
    # slot has no component to name its category. The slot's name still does;
    # a fitted component keeps deciding for itself.
    elsif component.nil? && sc_name&.start_with?("hardpoint_paint")
      :paints
    elsif component.nil? && (empty = empty_port_category)
      empty
    else
      case component&.component_type
      when *TYPE_CATEGORIES.keys
        TYPE_CATEGORIES[filed_type]
      when "EMP"
        :emp
      when "ExternalFuelTank"
        :external_fuel_tanks
      when "SalvageInternalStorage"
        :salvage_storage
      when "DockingCollar", "ToolArm"
        (component&.category == "refuel_boom") ? :utility : (component&.category || :unknown)
      else
        derived = component&.category || :unknown
        if derived.to_s == "module" && component&.component_type != "Module"
          :unknown
        else
          derived
        end
      end
    end
  end

  # An editable port the default loadout leaves empty -- the Idris-P's nose,
  # which takes a laser beam or a torpedo launcher -- has no part to name its
  # category; what it takes does.
  private def empty_port_category
    return unless Array(flags).include?("editable")

    taken = Array(types)
    if taken.include?("WeaponGun")
      :weapons
    elsif taken.intersect?(%w[MissileLauncher BombLauncher])
      :missile_racks
    elsif taken.intersect?(%w[Turret TurretBase])
      :turret
    elsif taken.include?("Module")
      :module
    end
  end

  # A turret or tool arm is filed by what it carries: the Moth's manned turrets
  # hold salvage heads, a Prospector's arm a mining laser. One that also carries
  # a gun stays a weapon.
  # Set by the loader, which knows the subtree before it writes the children; a
  # save outside a load reads the children this build has instead.
  attr_writer :carried_components

  # What carries a part rather than being one. A module port that carries a
  # tractor beam is still a module, so only these take their payload's group.
  CARRIER_TYPES = %w[Turret TurretBase UtilityTurret ToolArm].freeze

  private def payload_group
    return unless CARRIER_TYPES.include?(component&.component_type)

    types = (@carried_components || carried_components_in).map { |part| self.class.filed_type(part) }

    return if types.empty? || types.intersect?(%w[WeaponGun Missile Bomb])

    types.filter_map { |type| CARRIED_GROUPS[type] }.first
  end

  # The game files type several SureGrip and ViseLock tractor beams as
  # SalvageHead; only the `salvage_head_*` items are heads.
  def self.filed_type(component)
    type = component&.component_type
    return "TractorBeam" if type == "SalvageHead" && !component.sc_key.to_s.start_with?("salvage_head")

    type
  end

  private def filed_type
    self.class.filed_type(component)
  end

  # The children a build has, through that build's rows: a port a later build
  # dropped keeps its row, and the columns hold whichever environment loaded
  # last. A load names its own build, which is not yet the one served while it
  # runs.
  def carried_components_in(source = nil)
    children = (source ? hardpoints.in_build(source) : hardpoints.in_build)
      .includes(:component, builds: :component)

    children.flat_map do |child|
      facts = if source
        child.builds.find { |build| build.environment == source.environment && build.version == source.version }
      else
        child.facts
      end

      [facts&.component, *child.carried_components_in(source)]
    end.compact
  end

  # A collapsed pod is a spare stowed in a rack: it holds nothing, and counting
  # it would put sixteen extra pods on a MOLE.
  def ore_pod?
    return true if sc_name&.start_with?("hardpoint_mining_pod")

    sc_key = component&.sc_key.to_s
    sc_key.include?("mining_pod") && !sc_key.end_with?("_collapsed")
  end

  def set_group_key
    return if group_key.present? && source == "ship_matrix"

    self.group_key = group_keys.flatten.uniq.join("-").presence || group_keys(with_component: true).flatten.uniq.join("-")
  end

  def group_keys(with_component: false)
    if thruster_group?
      return [
        category,
        component&.type_data&.dig(:thruster_class),
        component&.type_data&.dig(:thrust_capacity)
      ].compact
    end

    [
      (component_id if with_component),
      (hardpoints.count if hardpoints.present? && hardpoints.count > 1),
      (hardpoints.map { |item| item.group_keys(with_component: true) } if hardpoints.present?)
    ].compact
  end
end
