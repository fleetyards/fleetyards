# frozen_string_literal: true

class Model < ApplicationRecord
  include ActionView::Helpers::NumberHelper
  include RoutingConcern
  include DerivedCargoHolds
  include ActiveStorageVariants
  include AttachmentRansackers
  include SoldAtShop

  attr_accessor :update_reason, :update_reason_description, :author_id

  # `name`, `description` and `ground` are here because an admin can edit all
  # three, not because the ship matrix writes them -- an edit with no history is
  # the gap, and the loader's own report reading them is the second reason.
  #
  # The `rsi_*` shadow columns are watched because they are **not** the live
  # column read twice: `mass` differs from `rsi_mass` on 196 of 246 models, and
  # `max_speed`, `pitch`, `yaw` and `roll` on 188. `Rsi::ModelsLoader` writes a
  # shadow on every run but the live column only when RSI moved `time_modified`
  # and the new value is not blank -- so a shadow that moves alone is the matrix
  # saying something we did not adopt, which nothing else records.
  has_paper_trail on: %i[update], only: %i[
    name description ground hidden
    rsi_id rsi_chassis_id rsi_name rsi_description rsi_classification rsi_focus rsi_size rsi_store_url
    rsi_length rsi_beam rsi_height rsi_mass rsi_cargo rsi_crew
    rsi_scm_speed rsi_max_speed rsi_pitch rsi_yaw rsi_roll
    classification production_status production_note foci stealth sc_role pledge_price length beam height mass
    cargo personal_inventory size crew scm_speed max_speed ground_max_speed ground_reverse_speed
    ground_acceleration ground_deceleration pitch yaw roll price
    store_url hydrogen_fuel_tank_size quantum_fuel_tank_size cargo_holds hydrogen_fuel_tanks
    quantum_fuel_tanks external_fuel_tanks refuel_boom storage_containers sales_page_url
    beds medical_beds weapon_racks lockers ejection_seats fabricator landing_services servicing_areas servicing_area_names
  ], meta: {
    author_id: :author_id,
    reason: :update_reason,
    reason_description: :update_reason_description
  }

  paginates_per 24
  max_paginates_per 240
  per_page_steps [*PageSizes.up_to(max_per_page), :all]

  belongs_to :manufacturer

  # The detachable bridge a ship docks in its default loadout. Its seats crew
  # the ship it is docked to, unlike a snub craft's.
  belongs_to :command_module, class_name: "Model", optional: true

  # What each build of the game says about this model's mechanics.
  has_many :builds, class_name: "ModelBuild", dependent: :destroy
  # The build we are being served from, which is the configured one unless its
  # load has not run yet. `current` on its own means *exactly* the configured
  # build and has to keep meaning that -- `ScData::CheckJob` asks it whether the
  # new build has landed -- so the resolution happens here.
  #
  # Without it `in_game?` is false for every ship during that window, and the
  # ship page hides its whole game-files view: 65 hardpoints on a 100i, gone,
  # while the catalogues beside it answered perfectly well from the patch behind.
  has_one :build,
    -> { current(::ScData::Source.current.served_for(ModelBuild)) },
    class_name: "ModelBuild", inverse_of: :model

  # The newest build of this environment that still describes the model, which is
  # what a model the export dropped falls back to. A hangar entry pointing at a
  # retired ship has to resolve to something.
  has_one :last_build,
    -> { newest },
    class_name: "ModelBuild", inverse_of: :model

  # A mechanics fact resolves the build first, then the column: the build we are
  # on, else the last build of this environment that described the model, else
  # what the row itself says.
  #
  # **The RSI ship matrix is deliberately not a layer here**, though the design
  # sketch had it sitting between the two. Measured before writing it: reading
  # `rsi_mass` and its five siblings above the column changes exactly one value
  # across 246 models, and that one change is a regression. For 30 of the 31
  # ships with no build the column already *holds* the matrix value, because
  # `Rsi::ModelsLoader` writes both. The 31st is the Retaliator Bomber, whose
  # column carries a game-file mass the sc_data loader wrote in April from a
  # build that still shipped it -- promoting the matrix there would replace a
  # real value with a staler one.
  #
  # The matrix earns a layer when it stops being copied into the column, which is
  # the change that moves `rsi_*` out of Model's columns entirely. Until then it
  # is the same value read twice.
  #
  # Build existence also cannot become this catalogue's filter the way it did for
  # equipment and components: 31 of 246 models are concept ships the matrix
  # carries and no build ever will, and filtering on a build row would hide every
  # one of them. `in_game` stays the flag.

  # Whether the build we are on describes this ship.
  #
  # Derived rather than stored. The column it replaces was a single boolean set
  # from whichever environment loaded last, so a ptu load overwrote what live had
  # said and a ship added in ptu appeared in the live view. A build row carries
  # its environment, so the same question has a different answer per source --
  # which is the whole point.
  #
  # This is not the catalogue filter: 31 of 246 models are concept ships no build
  # will ever describe, and hiding them would empty the catalogue of everything
  # not yet flying. `visible` and `active` stay what decides that.
  #
  # `build` is preloaded by `rendered_associations`, so a list costs no queries
  # for this.
  def in_game?
    build.present?
  end
  alias_method :in_game, :in_game?

  # Whether RSI sells upgrades (CCUs) into and out of a ship. The store only
  # lists the ones on sale today, and many come back only for a sale, so a CCU
  # once seen anywhere - the store, a synced hangar, a buy-back - counts for
  # good. A ship nobody has seen one for is not upgradable once it has been
  # listed long enough for one to show up; an admin overrides either way.
  CCU_OVERRIDES = %w[allowed none].freeze
  CCU_TARGET_STATUSES = %w[on_sale sales_only unknown none].freeze
  CCU_SOURCE_STATUSES = %w[known unknown none].freeze
  CCU_UNKNOWN_FOR = 90.days

  validates :ccu_override, inclusion: {in: CCU_OVERRIDES}, allow_nil: true

  def ccu_target_status
    return "none" if ccu_out_of_store? || ccu_override == "none"
    return "on_sale" if ccu_on_sale
    return "sales_only" if ccu_override == "allowed" || ccu_target_seen_at.present?

    ccu_unseen_status
  end

  # Whatever a CCU can reach can be upgraded further, so a ship seen as a
  # target counts as a source too.
  def ccu_source_status
    return "none" if ccu_out_of_store? || ccu_override == "none"
    return "known" if ccu_override == "allowed" || ccu_source_seen_at.present? || ccu_target_seen_at.present?

    ccu_unseen_status
  end

  def ccu_into? = ccu_target_status != "none"

  # Some upgrades exist only between variants of one hull, like the Kraken to
  # the Kraken Privateer. Where every upgrade seen into a ship is one of those,
  # only the ships they came from lead into it; nil means any ship does.
  def ccu_into_from_ids
    ccu_target_source_ids.presence unless ccu_override == "allowed"
  end

  def ccu_into_from?(model)
    ccu_into? && (ccu_into_from_ids.nil? || ccu_into_from_ids.include?(model.id))
  end

  # The ships a hangar plan can get: sold on the store at a price, or earned
  # in game; else one the user already holds or can buy back.
  def self.plannable_for(user)
    gettable = where.not(pledge_price: nil).or(where(ingame_only: true))
    return gettable if user.blank?

    pledges = user.buyback_pledges
    bought_back = Rsi::UpgradeTitles.models_by_name(
      pledges.where(kind: %w[ship package other]).flat_map(&:returned_ship_names)
    ).values.compact.map(&:id)

    gettable
      .or(where(id: user.vehicles.purchased.where(loaner: false).select(:model_id)))
      .or(where(id: bought_back))
      .or(where(rsi_id: pledges.where(kind: "upgrade").select(:upgrade_to_ship_id)))
  end

  # The ships `ccu_into?` holds for, in SQL: the store sells them, no admin
  # ruled them out, and an upgrade into them was seen or they are too new to
  # tell.
  scope :ccu_target, ->(flag = true) {
    condition = sanitize_sql_array([<<~SQL.squish, CCU_UNKNOWN_FOR.ago])
      models.player_ownable AND NOT models.ingame_only
      AND models.ccu_override IS DISTINCT FROM 'none'
      AND (models.ccu_on_sale OR models.ccu_override = 'allowed' OR models.ccu_target_seen_at IS NOT NULL
        OR models.created_at IS NULL OR models.created_at > ?)
    SQL

    ActiveModel::Type::Boolean.new.cast(flag) ? where(condition) : where.not(condition)
  }

  def ccu_out_of? = ccu_source_status != "none"

  # The store sells upgrades only for ships a player can pledge for there.
  private def ccu_out_of_store?
    ingame_only || !player_ownable
  end

  private def ccu_unseen_status
    (created_at.nil? || created_at > CCU_UNKNOWN_FOR.ago) ? "unknown" : "none"
  end

  # The filter keeps its name -- a ransacker wins over a same-named column -- so
  # `inGameEq` needs no API change. An `EXISTS` rather than the correlated
  # subquery the fact filters use, because this asks whether a row is there
  # rather than what it says, and the unique index answers it directly.
  ransacker(:in_game) do
    # The served build, like the association above: a filter answering a
    # different question from the flag it filters on would hide ships the page
    # then shows as in-game.
    source = ::ScData::Source.current.served

    Arel.sql(
      sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
        EXISTS (
          SELECT 1 FROM model_builds
          WHERE model_builds.model_id = models.id
            AND model_builds.environment = ?
            AND model_builds.version = ?
        )
      SQL
    )
  end

  # The build we are on, or the last one that described the model. A hangar entry
  # pointing at a ship the export dropped still has to resolve to something.
  def facts
    build || last_build
  end

  # An admin correction is a correction to the build we are on, so it has to
  # reach the build as well as the row.
  #
  # Deliberately the same rule the other three catalogues use, rather than the
  # curated-wins layer the design sketched. Measured over the whole paper_trail
  # history: an admin has edited **none** of these 27 facts. What they do curate
  # -- images, `sales_page_url`, dimensions, `pledge_price`, `production_status`,
  # `size`, `cargo` -- is outside the build entirely, dimensions included and
  # deliberately so.
  def update_with_facts(attributes)
    transaction do
      return false unless update(attributes)

      # Sliced to `FACTS`, which is also what keeps `author_id` and
      # `update_reason` off the build: both are `attr_accessor`s for
      # paper_trail's meta rather than columns, and the admin controller merges
      # them into the same hash.
      facts_attributes = attributes.to_h.symbolize_keys.slice(*ModelBuild::FACTS)
      if facts_attributes.key?(:cargo_holds)
        facts_attributes[:cargo] = cargo_holds_capacity(facts_attributes[:cargo_holds])
      end

      # Reloaded rather than read off the association: validating the row above
      # consults a fact reader, which caches whatever the build was at that
      # moment -- a nil, for a row whose build is written afterwards.
      reload_build&.update!(facts_attributes) if facts_attributes.present?

      true
    end
  end

  # One fact, for a query rather than a reader.
  #
  # A correlated subquery rather than the joined alias the other three catalogues
  # use, because Model is the one whose facts are reached **without** a join:
  # `Vehicle` sorts by `modelMass`, `modelScmSpeed`, `modelMaxSpeed` and
  # `modelGroundMaxSpeed` through its `model` association, and ransack builds
  # that join itself. An expression naming an alias nobody joined raises
  # `PG::UndefinedTable` -- measured, on the hangar.
  #
  # The `COALESCE` the other catalogues avoid is unavoidable here for the same
  # reason build existence cannot be this catalogue's filter: 31 of 246 models
  # are concept ships no build describes, and a filter that dropped them would
  # empty the catalogue of everything not yet flying.
  #
  # It is affordable because the subquery resolves at most one row per *model*,
  # not per result row -- Postgres memoizes on `vehicles.model_id`. Measured
  # against the columns on the largest sets in the database: the biggest hangar
  # (5,992 vehicles) 0.69ms against 1.09ms, the biggest fleet (9,598) 1.32ms
  # against 0.56ms, the models list 0.48ms against 0.30ms.
  # The served build. Softer than the others -- the COALESCE falls back to the
  # column, so this degrades to stale figures rather than to nothing -- which is
  # exactly why it would have gone unnoticed.
  def self.fact_sql(fact, source = ::ScData::Source.current.served)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      COALESCE(
        (SELECT model_facts.#{fact} FROM model_builds model_facts
          WHERE model_facts.model_id = models.id
            AND model_facts.environment = ?
            AND model_facts.version = ?),
        models.#{fact}
      )
    SQL
  end

  # Filtering and sorting read the build. Each shadows a real column of the same
  # name -- a ransacker wins over a column -- so every query parameter keeps
  # working untouched, with no API and no frontend change.
  ModelBuild::FILTERABLE.each do |fact|
    ransacker(fact) { Arel.sql(Model.fact_sql(fact)) }
  end

  # The hull's cargo plus, for every module slot, the largest cargo module it
  # takes -- the most the ship can carry once fitted. Modules of one slot are
  # alternatives, so they do not add up; modules with no known slot are taken
  # to share one. Mirrors `#max_cargo`.
  def self.max_cargo_sql
    <<~SQL.squish
      COALESCE(#{hull_cargo_sql}, 0) + COALESCE((
        SELECT SUM(slot_cargo) FROM (
          SELECT MAX(model_modules.cargo) AS slot_cargo
            FROM module_hardpoints
            JOIN model_modules ON model_modules.id = module_hardpoints.model_module_id
           WHERE module_hardpoints.model_id = models.id
             AND #{ModelModule.carrying_cargo_sql}
           GROUP BY module_hardpoints.slot
        ) cargo_slots
      ), 0)
    SQL
  end

  ransacker(:max_cargo) { Arel.sql(Model.max_cargo_sql) }

  def stock_loadout_stat
    LoadoutStat.for_environment(loadout_stats)
  end

  # A figure of the ship as it comes, for the source the reader is on. No guns
  # and no figures yet both sort as 0, rather than as a NULL that a descending
  # sort puts first. A vehicle without a loadout reads the same row.
  def self.stock_stat_sql(column)
    "COALESCE((#{LoadoutStat.stock_sql(column, "models.id")}), 0)"
  end

  # What the price filters send: `25-50` is 25 up to but not including 50, and
  # either end may be left open.
  def self.price_range(range)
    from, to = range.to_s.split("-")

    (from.to_i...(to.presence&.to_i || Float::INFINITY))
  end

  # Named after the predicate they replace: ransack tries a scope first, and the
  # predicate would read `25-50` as the number 25.
  scope :price_in, ->(*ranges) { where(price: ranges.map { |range| price_range(range) }) }
  scope :pledge_price_in, ->(*ranges) { where(pledge_price: ranges.map { |range| price_range(range) }) }

  LoadoutStat::LIST_FIGURES.each do |column, type|
    ransacker(column.to_sym, type:) { Arel.sql(Model.stock_stat_sql(column)) }
  end

  # The column still answers for a model no build describes -- every concept ship,
  # and every ship the export dropped before this table existed.
  ModelBuild::FACTS.each do |fact|
    define_method(fact) do
      value = facts&.public_send(fact)

      value.nil? ? super() : value
    end
  end

  # A build's nil is final for these, the way a module's medical beds are: the
  # column may hold another environment's interior, which a pre-rework build
  # must not show through.
  ModelBuild::INTERIOR_FACTS.each do |fact|
    define_method(fact) { facts ? facts.public_send(fact) : super() }
  end

  # Final for the same reason: every environment's load writes the column, so a
  # live build without services must not show the ones a PTU load wrote there.
  def landing_services
    facts ? facts.landing_services : super
  end

  # Final the same way: only a build's own seats eject.
  def ejection_seats
    facts ? facts.ejection_seats : super
  end

  # Final the same way: a build that drops the fabricator has none.
  def fabricator
    facts ? facts.fabricator : super
  end

  # Final the same way: a build without holds must not show another
  # environment's grids through.
  def cargo_holds
    facts ? facts.cargo_holds : super
  end

  # The column is the default environment's figure, curated or derived from its
  # holds. Another environment reads its own build's hull, under the same
  # conditions the column follows the holds, since a patch can move a ship's
  # grid off the hull and into a module.
  def cargo
    hull = hull_cargo_from_build

    hull.nil? ? super : hull
  end

  def self.default_environment?
    ::ScData::Source.current.environment == ::ScData::Source.default.environment
  end

  private def hull_cargo_from_build
    return if keep_cargo || production_status != "flight-ready" || Model.default_environment?

    build&.cargo
  end

  # `#cargo`, for a query.
  def self.hull_cargo_sql
    return "models.cargo" if default_environment?

    source = ::ScData::Source.current.served_for(ModelBuild)

    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      CASE WHEN models.keep_cargo OR models.production_status IS DISTINCT FROM 'flight-ready' THEN models.cargo
      ELSE COALESCE(
        (SELECT hull.cargo FROM model_builds hull
          WHERE hull.model_id = models.id AND hull.environment = ? AND hull.version = ?),
        models.cargo
      ) END
    SQL
  end

  # An admin's name for an area a blank field leaves out, so the page falls
  # back to the area's size rather than showing an empty label.
  before_validation do
    self.servicing_area_names = (servicing_area_names || {}).transform_values { |name| name.to_s.strip }.compact_blank
  end

  # Where on the ship those services apply, final the same way.
  def servicing_areas
    facts ? facts.servicing_areas : super
  end

  has_many :hardpoints, as: :parent, dependent: :destroy, autosave: true
  has_many :loadout_stats, as: :fitting, dependent: :delete_all
  has_many :components, through: :hardpoints

  has_many :vehicles, dependent: :destroy
  # Kept per player and model rather than per ship, so the ships going does not
  # take them.
  has_many :vehicle_loadouts, dependent: :destroy

  has_many :module_hardpoints, dependent: :destroy
  has_many :modules,
    through: :module_hardpoints,
    source: :model_module

  # Berths that arrive with a module rather than being built into the hull --
  # the Galaxy's med bay carries a vehicle lift, its refinery does not.
  has_many :module_docks, through: :modules, source: :docks

  # The slots a cargo module can fill, under the same conditions the ship page
  # lists its modules. A subquery rather than a join, so the scope survives
  # being eager loaded: a hangar filtering on a model column turns every
  # `includes` under the vehicle into one.
  has_many :cargo_module_hardpoints,
    -> { where(model_module_id: ModelModule.carrying_cargo.select(:id)) },
    class_name: "ModuleHardpoint",
    inverse_of: false

  # The slots a module with medical beds can fill, a subquery for the same reason.
  has_many :medical_module_hardpoints,
    -> { where(model_module_id: ModelModule.carrying_medical_beds.select(:id)) },
    class_name: "ModuleHardpoint",
    inverse_of: false

  has_many :module_packages,
    class_name: "ModelModulePackage",
    dependent: :destroy

  has_many :model_loaners,
    -> { where(hidden: false) },
    dependent: :destroy,
    inverse_of: :model
  has_many :loaners,
    through: :model_loaners,
    source: :loaner_model

  has_many :upgrade_kits, dependent: :destroy
  has_many :upgrades,
    through: :upgrade_kits,
    source: :model_upgrade

  has_many :paints,
    class_name: "ModelPaint",
    dependent: :destroy,
    inverse_of: :model

  has_many :sales,
    class_name: "ModelSale",
    dependent: :destroy,
    inverse_of: :model

  has_many :build_changes,
    class_name: "ModelBuildChange",
    dependent: :destroy,
    inverse_of: :model

  has_many :images,
    as: :gallery,
    dependent: :destroy,
    inverse_of: :gallery

  has_many :videos,
    dependent: :destroy

  has_many :model_snub_crafts,
    dependent: :destroy,
    inverse_of: :model

  has_many :snub_crafts,
    through: :model_snub_crafts,
    source: :snub_craft

  has_many :item_prices, as: :item, dependent: :destroy

  has_many :model_positions, dependent: :destroy

  has_many :docks, as: :parent, dependent: :destroy

  # The berths elsewhere that name this ship. Destroyed with it, matching the
  # cascade on the constraint -- a name for a ship that no longer exists says
  # nothing.
  has_many :dock_additions, dependent: :destroy

  has_many :cargo_holds_db, class_name: "CargoHold", as: :parent, dependent: :destroy
  has_many :cargo_hold_container_capacities, through: :cargo_holds_db

  # Everything `api/v1/models/_base.jbuilder` reaches for, in one place, because
  # a list endpoint that misses a piece pays for it once per row. The hangar
  # renders that partial for every vehicle, so it wants this nested under
  # `:model` and is the reason this is shared rather than inlined in a scope.
  #
  # `loaners` is named even though `model_loaners` is: they are different
  # associations, and preloading one leaves the other to query per row. The
  # manufacturer brings its own pictures, because its partial renders them.
  def self.rendered_associations
    [
      # Both, because every mechanics reader consults `build || last_build`.
      # Without them a ship list is two extra queries per row rather than two
      # for the page -- and the ships and hangar endpoints are the slow ones.
      :build, :last_build, :loadout_stats,
      {item_prices: ItemPrice::SHOP_LINK}, :loaners, :cargo_holds_db, :cargo_grid_export,
      {cargo_module_hardpoints: :model_module},
      {medical_module_hardpoints: {model_module: :build}},
      {manufacturer: Manufacturer.attachment_preloads},
      {model_loaners: :loaner_model}
    ] + list_attachment_preloads
  end

  # Every view a fleetchart can draw, in each state and colouring it offers.
  FLEETCHART_VIEW_ATTACHMENT_NAMES = %i[
    angled_view angled_rear_view bottom_view front_view
    port_view rear_view starboard_view top_view
  ].flat_map { |view|
    ["", "extended_", "landed_"].flat_map { |state|
      [:"#{state}#{view}", :"#{state}#{view}_colored"]
    }
  }.freeze

  def self.fleetchart_view_preloads
    names = FLEETCHART_VIEW_ATTACHMENT_NAMES.map { |name| :"#{name}_attachment" }

    attachment_preloads.select { |preload| names.include?(preload.keys.first) }
  end

  def self.list_attachment_preloads
    detail_only = (DETAIL_ATTACHMENT_NAMES + LOADOUT_PREVIEW_ATTACHMENT_NAMES).map { |name| :"#{name}_attachment" }

    attachment_preloads.reject { |preload| detail_only.include?(preload.keys.first) }
  end

  enum :dock_size,
    Dock.ship_sizes.keys.map(&:to_sym)

  serialize :cargo_holds, coder: YAML
  serialize :quantum_fuel_tanks, coder: YAML
  serialize :hydrogen_fuel_tanks, coder: YAML
  serialize :external_fuel_tanks, coder: YAML
  serialize :refuel_boom, coder: YAML
  serialize :storage_containers, coder: YAML
  serialize :weapon_racks, coder: YAML
  serialize :medical_beds, coder: YAML

  accepts_nested_attributes_for :videos, allow_destroy: true
  accepts_nested_attributes_for :docks, allow_destroy: true

  has_one_attached :store_image
  has_one_attached :rsi_store_image
  has_one_attached :fleetchart_image
  has_one_attached :top_view
  has_one_attached :port_view
  has_one_attached :front_view
  has_one_attached :angled_view
  has_one_attached :top_view_colored
  has_one_attached :port_view_colored
  has_one_attached :front_view_colored
  has_one_attached :angled_view_colored
  has_one_attached :brochure

  # The four a ship is drawn from, in the order every serializer prefers them.
  # Named here so a cache key can depend on the artwork rather than on the model
  # row, which attaching an image does not touch.
  IMAGE_ATTACHMENT_NAMES = %i[store_image angled_view_colored angled_view fleetchart_image].freeze

  IMAGE_ATTACHMENT_PRELOAD = IMAGE_ATTACHMENT_NAMES.map { |name| {"#{name}_attachment": :blob} }.freeze

  def image_attachments
    IMAGE_ATTACHMENT_NAMES.filter_map { |name| public_send(:"#{name}_attachment") }
  end
  has_one_attached :holo
  has_one_attached :extended_holo
  has_one_attached :extended_top_view
  has_one_attached :extended_port_view
  has_one_attached :extended_front_view
  has_one_attached :extended_angled_view
  has_one_attached :extended_top_view_colored
  has_one_attached :extended_port_view_colored
  has_one_attached :extended_front_view_colored
  has_one_attached :extended_angled_view_colored

  # The state a ship is in inside a hangar: gear down, and on some hulls the
  # wings folded. Mirrors the extended family rather than inventing a shape.
  has_one_attached :landed_holo
  has_one_attached :landed_top_view
  has_one_attached :landed_port_view
  has_one_attached :landed_front_view
  has_one_attached :landed_angled_view
  has_one_attached :landed_top_view_colored
  has_one_attached :landed_port_view_colored
  has_one_attached :landed_front_view_colored
  has_one_attached :landed_angled_view_colored

  # The picture a ship is shown by where there is room for one small image, best
  # first. An angled render is a cut-out, which reads at that size where the store
  # image -- a whole scene -- does not; the coloured one exists for some ships.
  PREVIEW_VIEWS = %i[angled_view_colored angled_view store_image].freeze

  def preview_view
    PREVIEW_VIEWS.map { |name| public_send(name) }.find(&:attached?)
  end

  # The picture a ship is shown by where it gets a whole one. A ship that is
  # never sold has no marketing art, only the renders from the game files, of
  # which the coloured flight render is the nearest to it.
  DISPLAY_IMAGE_VIEWS = %i[store_image angled_view_colored angled_view].freeze

  def display_image_attr
    DISPLAY_IMAGE_VIEWS.find { |name| public_send(name).attached? }
  end

  def display_image
    public_send(display_image_attr) if display_image_attr
  end

  # Only the ship page shows these, so a list neither preloads nor renders them:
  # the views are already about half the bytes of a model in one.
  DETAIL_VIEW_ATTACHMENT_NAMES = %i[
    angled_rear_view angled_rear_view_colored bottom_view bottom_view_colored
    rear_view rear_view_colored starboard_view starboard_view_colored
    extended_angled_rear_view extended_angled_rear_view_colored
    extended_bottom_view extended_bottom_view_colored
    extended_rear_view extended_rear_view_colored
    extended_starboard_view extended_starboard_view_colored
    landed_angled_rear_view landed_angled_rear_view_colored
    landed_bottom_view landed_bottom_view_colored
    landed_rear_view landed_rear_view_colored
    landed_starboard_view landed_starboard_view_colored
  ].freeze

  # The painted, animated holos of each pose, each also exported lite with a
  # smaller paint atlas of its own.
  TEXTURED_HOLO_ATTACHMENT_NAMES = %i[
    holo_textured holo_textured_lite extended_holo_textured extended_holo_textured_lite
    landed_holo_textured landed_holo_textured_lite
  ].freeze

  # A variant whose own colours are a livery of its base ship's -- the Gladius
  # Valiant -- shows the base ship's textured holos repainted with these, the
  # same maps a ModelPaint carries.
  LIVERY_MAP_ATTACHMENT_NAMES = %i[
    holo_texture holo_texture_orm holo_texture_stencil
    holo_texture_lite holo_texture_orm_lite holo_texture_stencil_lite
  ].freeze

  # Each pose's holo as USDZ, which AR Quick Look opens as it is instead of the
  # page converting the holo on the device.
  AR_HOLO_ATTACHMENT_NAMES = %i[holo_usdz landed_holo_usdz extended_holo_usdz].freeze
  USDZ_CONTENT_TYPE = "model/vnd.usdz+zip"

  DETAIL_ATTACHMENT_NAMES = (
    DETAIL_VIEW_ATTACHMENT_NAMES + TEXTURED_HOLO_ATTACHMENT_NAMES + LIVERY_MAP_ATTACHMENT_NAMES +
    AR_HOLO_ATTACHMENT_NAMES
  ).freeze

  # The same export without the interior, for devices that cannot load the full
  # one. Lists carry these beside `holo`: a vehicle in the hangar opens its holo
  # from the list's copy of the model.
  LITE_HOLO_ATTACHMENT_NAMES = %i[holo_lite extended_holo_lite landed_holo_lite].freeze

  (DETAIL_ATTACHMENT_NAMES + LITE_HOLO_ATTACHMENT_NAMES).each { |name| has_one_attached name }

  # The holo of each pose without the components a player can swap. The loadout
  # preview mounts the picked ones on a pose's hull at that pose's
  # `hardpoint_transforms`, and is served that hull with those rather than in
  # the media payload. The textured ones share the lite textured holo's atlas,
  # so a paint's lite maps fit them.
  LOADOUT_PREVIEW_ATTACHMENT_NAMES = %i[
    holo_hull extended_holo_hull landed_holo_hull
    holo_textured_hull extended_holo_textured_hull landed_holo_textured_hull
  ].freeze

  LOADOUT_PREVIEW_ATTACHMENT_NAMES.each { |name| has_one_attached name }

  has_one :hardpoint_transforms_record, class_name: "ModelHardpointTransforms", dependent: :delete, autosave: true

  def hardpoint_transforms
    hardpoint_transforms_record&.data
  end

  # The export's cargo grids alone, for lists that place every ship's holds:
  # the rest of the export is far larger and none of their business. Measured
  # with the ship extended where there is such an export, since that is the
  # pose a ship carries cargo in; a ship that moves no grid there is the same
  # either way.
  has_one :cargo_grid_export,
    -> {
      select(:id, :model_id, Arel.sql(
        "COALESCE(NULLIF(extended_data -> 'cargo_grids', '[]'::jsonb), data -> 'cargo_grids') AS cargo_grids"
      ))
    },
    class_name: "ModelHardpointTransforms"

  def measured_cargo_placements
    @measured_cargo_placements ||= CargoGridPlacements.call(cargo_grid_export&.read_attribute(:cargo_grids))
  end

  def hardpoint_transforms=(data)
    (hardpoint_transforms_record || build_hardpoint_transforms_record).data = data
  end

  # How each door of the flight hull holo opens, as the ship views publish it.
  def holo_doors
    hardpoint_transforms_record&.doors
  end

  def holo_doors=(doors)
    (hardpoint_transforms_record || build_hardpoint_transforms_record).doors = doors
  end

  # The same export for the other poses, placed on that pose's hull holo.
  HULL_POSES = %w[extended landed].freeze

  HULL_POSES.each do |pose|
    define_method(:"#{pose}_hardpoint_transforms") { hardpoint_transforms_record&.public_send(:"#{pose}_data") }
    define_method(:"#{pose}_holo_doors") { hardpoint_transforms_record&.public_send(:"#{pose}_doors") }

    define_method(:"#{pose}_hardpoint_transforms=") do |data|
      (hardpoint_transforms_record || build_hardpoint_transforms_record).public_send(:"#{pose}_data=", data)
    end

    define_method(:"#{pose}_holo_doors=") do |doors|
      (hardpoint_transforms_record || build_hardpoint_transforms_record).public_send(:"#{pose}_doors=", doors)
    end
  end

  LOADOUT_STATES = ["flight", *HULL_POSES].freeze

  # The poses the loadout preview can show: the flight one, and each other one
  # whose hull holo and ports are both in.
  def loadout_states
    ["flight", *HULL_POSES.select { |pose| loadout_hull(pose).attached? && loadout_transforms(pose)&.dig("ports") }]
  end

  def loadout_hull(state) = public_send(:"#{loadout_prefix(state)}holo_hull")

  def loadout_textured_hull(state) = public_send(:"#{loadout_prefix(state)}holo_textured_hull")

  def loadout_transforms(state) = public_send(:"#{loadout_prefix(state)}hardpoint_transforms")

  def loadout_doors(state) = public_send(:"#{loadout_prefix(state)}holo_doors")

  private def loadout_prefix(state) = HULL_POSES.include?(state) ? "#{state}_" : ""

  # The servicing areas placed on a pose's holo, numbered as the ship's page
  # numbers them; an area the build does not list comes after those.
  def holo_servicing_areas(state = "flight")
    placed = loadout_transforms(state)&.fetch("servicing_areas", nil) || []
    listed_areas = servicing_areas || []
    keys = listed_areas.pluck("key")
    unlisted = keys.size

    placed
      .map do |area|
        key = "#{area["container"]}##{area["name"]}"
        listed = keys.index(key)
        # The build's own size where it lists the area, so the editor and the
        # ship's page show the same one.
        width, height, length = area["size"]
        dimensions = listed ? listed_areas[listed] : {"width" => width, "length" => length, "height" => height}

        area.merge(
          "key" => key,
          "index" => listed ? listed + 1 : (unlisted += 1),
          "label" => servicing_area_names[key].presence,
          "width" => dimensions["width"].to_f,
          "length" => dimensions["length"].to_f,
          "height" => dimensions["height"].to_f
        )
      end
      .sort_by { |area| area["index"] }
  end

  # The fleetchart sizes a ship from the pixel dimensions of the view it draws,
  # so transparent padding around the hull reads as part of the ship. The store
  # images are left alone: they are framed artwork, not measured against
  # anything. See AttachmentTrimmer.
  trim_attachment :top_view, :port_view, :front_view, :angled_view,
    :top_view_colored, :port_view_colored, :front_view_colored, :angled_view_colored,
    :extended_top_view, :extended_port_view, :extended_front_view, :extended_angled_view,
    :extended_top_view_colored, :extended_port_view_colored,
    :extended_front_view_colored, :extended_angled_view_colored,
    :landed_top_view, :landed_port_view, :landed_front_view, :landed_angled_view,
    :landed_top_view_colored, :landed_port_view_colored,
    :landed_front_view_colored, :landed_angled_view_colored,
    *DETAIL_VIEW_ATTACHMENT_NAMES

  # Which holo describes which set of columns. A ship is measured from the file
  # that shows it in that state, so attaching one is what fills them -- no task
  # to remember to run, and the admin sees the numbers on the next reload.
  HOLO_DIMENSIONS = {
    "holo" => %i[length beam height],
    "landed_holo" => %i[landed_length landed_beam landed_height],
    "extended_holo" => %i[extended_length extended_beam extended_height]
  }.freeze

  # Stamped when a measurement lands, so the metrics page can stop offering the
  # game-file figure as a correction to a number read off a mesh. Only the
  # flying set has an `sc_*` counterpart, so only that holo records one.
  HOLO_MEASURED_AT = {"holo" => :dimensions_measured_at}.freeze

  after_commit :measure_attached_holos, if: :has_new_holos?

  # A replaced holo is not the file the stamp vouched for: until it is measured
  # itself, nothing says it is in meters.
  before_save :forget_replaced_holo_measurements

  before_save :update_slugs

  before_save :update_from_hardpoints
  before_create :set_last_updated_at

  after_save :send_on_sale_notification, if: :saved_change_to_on_sale?
  after_save :record_sale, if: :saved_change_to_on_sale?
  after_save :broadcast_update
  # Every new ship starts hidden, so publishing it is when it becomes new to
  # anyone: the matrix sync does that for every ship it lists, an admin for one
  # that only the game files know, which may never have an `rsi_id`. After
  # commit, so a rolled-back publish announces nothing.
  after_commit :send_new_model_notification, if: -> { saved_change_to_hidden?(to: false) }

  validates :name, presence: true, uniqueness: {scope: :manufacturer_id}
  VEHICLE_SIZE = "vehicle"

  # What the column is allowed to say. It was a free string until now, and the
  # RSI matrix capitalises its own vocabulary -- "Small", "Capital" -- so six
  # ships sat in a class of their own that nothing filtered on. The loader
  # downcases what it copies; this is what stops anything else from adding a
  # spelling.
  SIZES = %w[vehicle snub small medium large extra_large capital].freeze

  # An empty string is neither a size nor an absence, and two ships carried one.
  normalizes :size, with: ->(size) { size.to_s.strip.downcase.presence }

  validates :size, inclusion: {in: SIZES}, allow_nil: true

  CLASSIFICATIONS = %w[combat competition exploration ground industrial multi support transport].freeze

  # The ship matrix writes its own: "Combat" where we keep "combat", and a few
  # words of its own for the ones we name differently. Each spelling the
  # filters were handed became an option of its own beside ours.
  CLASSIFICATION_ALIASES = {
    "multi-role" => "multi",
    "starter" => "multi",
    "transporter" => "transport",
    "destroyer" => "combat"
  }.freeze

  normalizes :classification, with: ->(classification) {
    classification = classification.to_s.strip.downcase.presence
    CLASSIFICATION_ALIASES.fetch(classification, classification)
  }

  validates :classification, inclusion: {in: CLASSIFICATIONS}, allow_nil: true

  # The catalogue's own words for what a ship is for, in the order a list of
  # them is shown. A ship carries any number; the sources' wording stays in
  # `rsi_focus` and `sc_role`.
  FOCI = %w[
    light_fighter medium_fighter heavy_fighter snub_fighter fighter
    bomber gunship interdiction dropship minelayer
    corvette frigate destroyer battlecruiser warship
    tank anti_air assault
    freight passenger touring carrier merchant
    mining refining salvage cleaning construction fabrication science data
    medical refuel repair recovery
    expedition pathfinder racing starter generalist modular
  ].freeze

  # Each of these brings the broader key along, so "every fighter" is one pick
  # in a filter that matches any of the keys it is given.
  FOCUS_UMBRELLAS = {
    "light_fighter" => "fighter",
    "medium_fighter" => "fighter",
    "heavy_fighter" => "fighter",
    "snub_fighter" => "fighter",
    "corvette" => "warship",
    "frigate" => "warship",
    "destroyer" => "warship",
    "battlecruiser" => "warship"
  }.freeze

  # Without the umbrellas: a crew slot asking for a light fighter must not
  # accept every fighter.
  def self.ordered_foci(foci)
    Array(foci).map { |key| key.to_s.strip }.compact_blank.uniq.sort_by { |key| FOCI.index(key) || FOCI.size }
  end

  normalizes :foci, with: ->(foci) {
    keys = ordered_foci(foci)
    ordered_foci(keys + keys.filter_map { |key| FOCUS_UMBRELLAS[key] })
  }

  include FociList

  # NOT NULL columns whose default of 0 already reads as "unknown", so an admin
  # clearing one sends it back there rather than into a constraint violation.
  normalizes :length, :beam, :height, :mass, with: ->(value) { value || 0 }, apply_to_nil: true

  VEHICLE_SIZES = %w[
    extra_extra_small extra_small small medium large extra_large extra_extra_large
  ].freeze

  validates :vehicle_size, inclusion: {in: VEHICLE_SIZES}, allow_nil: true
  validate :vehicle_size_belongs_to_a_vehicle

  # Quick Look is handed this file as it is, and it opens nothing else.
  validate :ar_holos_are_usdz

  DEFAULT_SORTING_PARAMS = "name asc"
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc", "createdAt asc", "createdAt desc", "length asc", "length desc",
    "beam asc", "beam desc", "height asc", "height desc", "mass asc", "mass desc", "cargo asc",
    "cargo desc", "manufacturerName asc", "manufacturerName desc", "pledgePrice asc",
    "pledgePrice desc", "price asc", "price desc", "scmSpeed asc", "scmSpeed desc", "maxSpeed asc",
    "maxSpeed desc", "groundMaxSpeed asc", "groundMaxSpeed desc", "productionStatus asc",
    "productionStatus desc", "rsiId asc", "rsiId desc", "maxWeaponSize asc", "maxWeaponSize desc",
    "alpha asc", "alpha desc", "burstDps asc", "burstDps desc", "sustainedDpsMax asc", "sustainedDpsMax desc"
  ]
  ADMIN_SORTING_PARAMS = ALLOWED_SORTING_PARAMS + %w[
    updatedAt crew hydrogenFuelTankSize quantumFuelTankSize hidden active
  ].flat_map { |field| ["#{field} asc", "#{field} desc"] }

  ransack_alias :manufacturer, :manufacturer_slug
  ransack_alias :search, :name_or_slug_or_manufacturer_slug

  ransack_attachment :front_view, :fleetchart_image, :top_view_colored, :holo

  def self.ransackable_attributes(auth_object = nil)
    [
      "active", "alpha", "base_model_id",
      "beam", "burst_dps", "cargo", "cargo_holds", "classification", "created_at", "crew", "description",
      "dimensions_measured_at", "dock_size", "erkul_identifier", "fleetchart_image",
      "fleetchart_offset_length", "front_view",
      "ground", "ground_acceleration",
      "ground_deceleration", "ground_max_speed", "ground_reverse_speed", "height", "hidden",
      "holo", "holo_colored", "hydrogen_fuel_tank_size", "hydrogen_fuel_tanks", "id", "id_value", "in_game", "ingame_only", "can_land_on_planets",
      "images_count", "last_updated_at", "length", "loaners_count",
      "manufacturer", "manufacturer_id", "mass", "max_cargo", "max_speed", "max_weapon_size", "model_paints_count", "module_hardpoints_count",
      "name", "notified", "on_sale", "personal_inventory", "pitch", "player_ownable", "pledge_price", "positions_need_curation", "price",
      "production_note",
      "production_status", "quantum_fuel_tank_size", "quantum_fuel_tanks", "roll", "rsi_beam",
      "rsi_cargo", "rsi_chassis_id", "rsi_classification", "rsi_description", "rsi_focus",
      "rsi_height", "rsi_id", "rsi_length", "rsi_mass", "rsi_max_speed",
      "rsi_crew", "rsi_name", "rsi_pitch", "rsi_roll", "rsi_scm_speed", "rsi_size", "rsi_slug",
      "rsi_store_url", "rsi_yaw", "sales_page_url", "sc_beam", "sc_height", "sc_key",
      "sc_length", "scm_speed", "search",
      "size", "slug", "stealth", "store_images_updated_at", "store_url", "sustained_dps_max", "top_view_colored",
      "updated_at", "upgrade_kits_count", "videos_count", "yaw"
    ]
  end

  def self.ransackable_associations(auth_object = nil)
    [
      "components", "docks", "images", "loaners", "manufacturer",
      "model_loaners", "model_snub_crafts", "module_hardpoints", "module_packages",
      "modules", "paints", "snub_crafts", "upgrade_kits", "upgrades", "vehicles",
      "versions", "videos"
    ]
  end

  def self.ordered_by_name
    order(name: :asc)
  end

  PRODUCTION_STATUSES = %w[in-concept in-production flight-ready].freeze

  def sc_data_identifier
    sc_key.presence || slug&.tr("-", "_")
  end

  def self.production_status_filters
    PRODUCTION_STATUSES.map do |item|
      Filter.new(
        category: "productionStatus",
        label: item.humanize,
        value: item
      )
    end
  end

  def self.classification_filters
    CLASSIFICATIONS.map do |item|
      Filter.new(
        category: "classification",
        label: classification_label(item),
        value: item
      )
    end
  end

  # The key, not the integer behind it. `dock_size` is a Rails enum, so the
  # payload and the update input both speak in names -- an option carrying `2`
  # matches nothing on the way in and is rejected as a non-string on the way out.
  def self.dock_size_filters
    Model.dock_sizes.keys.map do |key|
      Filter.new(
        category: "dock_size",
        label: key.humanize,
        value: key
      )
    end
  end

  # Eight values, read off the column rather than out of a model. Building them
  # in Ruby loaded every visible ship in full to look at one string on each.
  def self.classifications
    Model.visible.active.order(:classification).distinct.pluck(:classification).compact_blank
  end

  # Every key, in the vocabulary's order. Narrowed to one classification, only
  # the keys its ships carry, so picking "industrial" offers no fighters.
  def self.focus_filters(classification: nil)
    keys = FOCI
    if classification.present?
      present = Model.visible.active.where(classification:).pluck(Arel.sql("DISTINCT unnest(foci)"))
      keys &= present
    end

    keys.map do |key|
      Filter.new(
        category: "focus",
        label: focus_label(key),
        value: key
      )
    end
  end

  def self.focus_label(key)
    I18n.t("filter.model.focus.items.#{key}")
  end

  def self.classification_label(key)
    return if key.blank?

    I18n.t("filter.model.classification.items.#{key}", default: key.humanize)
  end

  def self.size_label(key)
    return if key.blank?

    I18n.t("filter.model.size.items.#{key}", default: key.humanize)
  end

  # For reading rather than filtering: "Medium Fighter" says what "Medium
  # Fighter, Fighter" does, so an umbrella is left out where one of its own keys
  # is there.
  def self.focus_labels(foci)
    implied = foci.filter_map { |key| FOCUS_UMBRELLAS[key] }
    (foci - implied).map { |key| focus_label(key) }
  end

  def foci_labels
    Model.focus_labels(foci)
  end

  # The ladder a berth is measured against, smallest first. Only meaningful
  # where `size` is "vehicle"; a ship has none.
  #
  # Curated, not derived. Volume orders most of them correctly but not the
  # Cyclone, whose recorded beam of 8.75m is wider than an Ursa and puts it a
  # class too high.
  def self.vehicle_size_filters
    VEHICLE_SIZES.map do |item|
      Filter.new(
        category: "vehicle_size",
        label: item.humanize,
        value: item
      )
    end
  end

  def self.size_filters
    SIZES.map do |item|
      Filter.new(
        category: "size",
        label: size_label(item),
        value: item
      )
    end
  end

  def self.year(year)
    where("created_at <= ? AND created_at >= ?", "#{year}-12-31", "#{year}-01-01")
  end

  def self.visible
    where(hidden: false)
  end

  def self.active
    where(active: true)
  end

  # Ships that never reach the pledge store: an ATLS IKTI is bought with aUEC in
  # game, an F7A Hornet Mk II comes out of an upgrade kit. Says nothing about
  # whether a player can own one -- that is `player_ownable` -- nor whether the
  # current build ships it, which is `in_game`. It is what separates a missing
  # `pledge_price` from one that is never coming.
  def self.ingame_only
    where(ingame_only: true)
  end

  def self.pledge_store
    where(ingame_only: false)
  end

  # Where the curated dimensions disagree with what the loader read from the game
  # files. `sc_*` is rewritten on every load; `length`/`beam`/`height` are what
  # `Dock#fits?` and the public payload use, and nothing keeps the two in step --
  # 111 of the 216 models carrying both had drifted when this was added.
  #
  # Not every difference is a mistake: the Hull C is recorded expanded at 125 m
  # against 91 m in the files, which is a deliberate curation. So this finds them
  # to look at, and the taking-over happens one field at a time.
  #
  # `IS DISTINCT FROM` rather than `<>`, which is NULL when either side is, and
  # would drop a model whose game-file height the loader never wrote.
  #
  # The filter offers yes and no, so `false` answers the opposite question --
  # the models the loader described and whose dimensions match it -- rather than
  # falling through to everything, which would have made "no" indistinguishable
  # from clearing the filter.
  DIMENSION_DRIFT_SQL = <<~SQL.squish
    models.length IS DISTINCT FROM models.sc_length
    OR models.beam IS DISTINCT FROM models.sc_beam
    OR models.height IS DISTINCT FROM models.sc_height
  SQL

  scope :dimensions_drifted, ->(flag = true) {
    described = where.not(sc_length: nil)

    if ActiveModel::Type::Boolean.new.cast(flag)
      described.where(DIMENSION_DRIFT_SQL)
    else
      described.where.not(DIMENSION_DRIFT_SQL)
    end
  }

  # A liveried variant carries a copy of its base ship's textured holo, so
  # the attachment alone says whether there is one to show.
  scope :with_textured_holo, -> {
    where(id: ActiveStorage::Attachment.where(record_type: name, name: TEXTURED_HOLO_ATTACHMENT_NAMES).select(:record_id))
  }

  # The views the chart takes a ship's size from, without which it cannot draw it.
  FLEETCHART_SIZING_ATTACHMENT_NAMES = %w[
    angled_view angled_view_colored port_view port_view_colored top_view top_view_colored
  ].freeze

  scope :has_fleetchart_views, -> {
    where(id: ActiveStorage::Attachment.where(record_type: name, name: FLEETCHART_SIZING_ATTACHMENT_NAMES).select(:record_id))
  }

  # Any of the keys, as `classification_in` matches any of its values. Named
  # after the field it replaces, so `focusIn` keeps meaning what it always did,
  # and a focus as a link from before the keys words it ("Heavy Fighter") is
  # read as the keys it maps to.
  scope :focus_in, ->(*values) {
    where("models.foci && ARRAY[?]::varchar[]", focus_keys(values).presence || [""])
  }

  def self.focus_keys(values)
    Array(values).flatten.map(&:to_s).flat_map do |value|
      FOCI.include?(value) ? [value] : ::Models::FocusMapping.call(value).foci
    end
  end

  # Ships that give a ship landed in their hangar or on their pads every one of
  # the services asked for, by the served build like every other fact filter.
  scope :with_landing_services, ->(*services) {
    services = services.flatten.map(&:to_s) & ModelBuild::LANDING_SERVICES

    where("#{landing_services_sql} @> ?::jsonb", services.to_json)
  }

  # The served build's services, none where it has none: the column answers only
  # for a model no served build describes, as the reader above does.
  def self.landing_services_sql(source = ::ScData::Source.current.served)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      COALESCE(
        (SELECT COALESCE(model_facts.landing_services, '[]'::jsonb) FROM model_builds model_facts
          WHERE model_facts.model_id = models.id
            AND model_facts.environment = ?
            AND model_facts.version = ?),
        models.landing_services,
        '[]'::jsonb
      )
    SQL
  end

  def self.ransackable_scopes(auth_object = nil)
    ["dimensions_drifted", "sold_at_shop", "focus_in", "ccu_target", "has_fleetchart_views", "price_in", "pledge_price_in",
      "with_landing_services"]
  end

  def self.ransackable_scopes_skip_sanitize_args
    %i[price_in pledge_price_in]
  end

  # A ship offers a berth either because one is built into it or because a
  # module it can mount brings one. Two subqueries rather than a join: a model
  # with several docks would otherwise come back several times.
  def self.with_dock
    own = Dock.where(parent_type: "Model").select(:parent_id)
    through_modules = ModuleHardpoint
      .where(model_module_id: Dock.where(parent_type: "ModelModule").select(:parent_id))
      .select(:model_id)

    where(id: own).or(where(id: through_modules))
  end

  # The job reads the axes in the frame the export pipeline uses, so a holo
  # from somewhere else would be labelled by that frame too. A wrong assignment
  # is visible and editable rather than silent.
  def measure_attached_holos
    new_holo_names.each do |name|
      columns = HOLO_DIMENSIONS.fetch(name)

      MeasureHoloJob.perform_async(
        id, name, send(name).blob&.id, MeasureHoloJob.snapshot(self, columns)
      )
    end
  end

  # `new_attachment_names` comes from ActiveStorageVariants, which captures them
  # in `after_save` -- `attachment_changes` is already empty by `after_commit`.
  private def new_holo_names
    new_attachment_names & HOLO_DIMENSIONS.keys
  end

  private def has_new_holos?
    new_holo_names.any?
  end

  # Only what this save attaches, so a record stays editable whatever it holds.
  private def ar_holos_are_usdz
    AR_HOLO_ATTACHMENT_NAMES.each do |name|
      change = attachment_changes[name.to_s]
      blob = change.blob if change.respond_to?(:blob)

      next if blob.nil? || blob.content_type == USDZ_CONTENT_TYPE

      errors.add(name, :not_a_usdz)
    end
  end

  private def forget_replaced_holo_measurements
    HOLO_MEASURED_AT.each do |name, column|
      self[column] = nil if attachment_changes.key?(name)
    end
  end

  def update_from_hardpoints
    set_cargo_from_hardpoints
    set_quantum_fuel_from_hardpoints
    set_hydrogen_fuel_from_hardpoints
  end

  # `cargo` is one column for every source, so only a save under the default
  # source derives it: a ptu load must not write ptu holds into it.
  def set_cargo_from_hardpoints
    return if keep_cargo || !::ScData::Source.current.default?

    # Otherwise the holds only fill in a figure nobody gave, or follow holds
    # that changed.
    fills_gap = cargo_holds.present? &&
      (cargo.blank? || cargo.zero? || cargo_holds_change_to_be_saved)
    return unless cargo_from_holds_only? || fills_gap

    self.cargo = cargo_holds_capacity(holds_for_cargo)

    # Holds that went away take their rows with them, or the cargo grid tool and
    # the cargo finder keep placing containers in them.
    update_cargo_holds_db if cargo_holds_change_to_be_saved || (holds_for_cargo.present? && (fills_gap || missing_cargo_hold_rows?))
  end

  # Holds in the column with no rows to show them: the cargo grid tool lists a
  # ship by its rows, and the Liberator had none while its figure stood.
  private def missing_cargo_hold_rows?
    persisted? && !cargo_holds_db.exists?
  end

  # Once a ship flies and the game files know it, its cargo is what its holds
  # take, and nothing else. The official figure from the RSI page counts what
  # RSI lists (102 SCU on a Retaliator whose hull holds none, its cargo modules
  # already included; ore pods and salvage storage on the mining and salvage
  # ships), and would sit under every module added on top of it.
  #
  # Only once the game files know the ship -- a build, or holds arriving in this
  # very save -- or a flying ship the loader never matched would lose the only
  # figure it has.
  def cargo_from_holds_only?
    production_status == "flight-ready" &&
      (in_game? || cargo_holds_change_to_be_saved)
  end

  # The holds this save writes, ahead of the build that will carry them: the
  # loader sets the column before it writes the new build, and the reader would
  # still answer with the build before it.
  def holds_for_cargo
    cargo_holds_change_to_be_saved ? self[:cargo_holds] : cargo_holds
  end

  def cargo_holds_capacity(holds = cargo_holds)
    (holds || []).sum do |cargo_hold|
      cargo_hold.dig("capacity")&.to_f || 0
    end
  end

  def set_quantum_fuel_from_hardpoints
    return if quantum_fuel_tanks.blank? || (quantum_fuel_tank_size.present? && !quantum_fuel_tanks_change_to_be_saved)

    self.quantum_fuel_tank_size = quantum_fuel_tanks.sum do |item|
      item["capacity"]
    end
  end

  def set_hydrogen_fuel_from_hardpoints
    return if hydrogen_fuel_tanks.blank? || (hydrogen_fuel_tank_size.present? && !hydrogen_fuel_tanks_change_to_be_saved)

    self.hydrogen_fuel_tank_size = hydrogen_fuel_tanks.sum do |item|
      item["capacity"]
    end
  end

  # What the ship can do with its thrusters, in m/s^2. Main thrusters push it
  # forward, retro thrusters stop it, and the export gives every thruster a
  # `thrust_capacity` in newtons -- so with a mass this is Newton's second law and
  # nothing more.
  #
  # This replaces four columns that claimed to be accelerations and held
  # **seconds**: the Razor's old `scm_speed_acceleration` of 1.41 is the time it
  # takes to reach SCM speed, which is `scm_speed / main_acceleration`. Every
  # figure those columns expressed still follows from these two and a speed the
  # model already carries, and these say what they hold.
  #
  # The loader passes the mass of the build it is loading: the column still holds
  # the last load's, which is nothing at all on a ship's first.
  def accelerations_from_hardpoints(source = ::ScData::Source.current, mass: read_attribute(:mass))
    thrust = {"Main" => 0.0, "Retro" => 0.0}

    thruster_components(source).each do |data|
      next unless thrust.key?(data["thruster_type"])
      # Typed `Main` like the rest, but they lift the ship instead of pushing it.
      next if data["thruster_class"].to_s == "vtol"

      thrust[data["thruster_type"]] += data["thrust_capacity"].to_f
    end

    weight = mass.to_f

    # Nothing to say rather than zero. A stored 0 claims the ship cannot move; a
    # nil says we do not know -- which is the truth for a catalogue loaded before
    # the export named `thruster_type`, and for a ship with no thrusters fitted.
    return {} if weight.zero? || thrust.values.sum.zero?

    {
      main_acceleration: (thrust["Main"] / weight).round(2),
      retro_acceleration: (thrust["Retro"] / weight).round(2)
    }
  end

  # Every thruster the loadout fits, as the export described it.
  #
  # A component whose `type_data` cannot be deserialized is skipped rather than
  # raised on. Those exist: a loader version wrote them as
  # `HashWithIndifferentAccess`, which the YAML coder's safe load refuses to read
  # back, and a single one of them would otherwise take down a whole load. Every
  # load rewrites the column, so they heal rather than accumulate.
  # Narrowed to the build in force: a thruster port a build dropped keeps its
  # row now that the loadout is retired rather than destroyed, and it would go
  # on contributing thrust to the accelerations and fuel consumption derived
  # from this.
  # The source is passed rather than read from `ScData::Source`: both callers are
  # the models loader, and a loader can be pointed at an environment by setting
  # `sc_environment` without `ScData::Source.with` around it.
  private def thruster_components(source)
    hardpoints.in_build(source).includes(:component).where(group: :thruster).filter_map do |hardpoint|
      next if hardpoint.component.blank?

      begin
        data = hardpoint.component.type_data
      rescue Psych::Exception
        next
      end

      data if data.is_a?(Hash)
    end
  end

  public

  # Seconds from a standstill to SCM speed, and from SCM speed back to one. Not
  # stored: they are the two facts above against a speed already on the record,
  # and storing them would be the same number written twice.
  def seconds_to_scm_speed
    seconds_for(scm_speed, main_acceleration)
  end

  def seconds_to_stop_from_scm_speed
    seconds_for(scm_speed, retro_acceleration)
  end

  def seconds_to_max_speed
    seconds_for(max_speed, main_acceleration)
  end

  private def seconds_for(speed, acceleration)
    return if speed.blank? || acceleration.blank? || acceleration.to_f.zero?

    (speed.to_f / acceleration.to_f).round(2)
  end

  public

  # Returns rather than assigns, so the loader can put it through `update_params`
  # like every other game-file fact and it reaches the build as well as the row.
  # Assigning it here is what kept it out of both.
  #
  # What the ship's thrusters draw from its fuel network at full thrust, in
  # µSCU per second: each one's draw per 10 kN of thrust times its thrust, as
  # erkul works it out. A thruster from a tree parsed before the draw was read
  # adds nothing rather than a guess.
  def fuel_consumption_from_hardpoints(source = ::ScData::Source.current)
    thrusters = thruster_components(source)

    thrusters.sum do |thruster|
      thrust = thruster["thrust_capacity"].to_f
      draw = thruster["fuel_burn_scu_per10_k_newton"].to_f

      thrust / 10_000 * draw * 1_000_000
    end.round(2)
  end

  def rsi_store_url
    "#{Rails.configuration.rsi.endpoint}#{store_url}"
  end

  def rsi_sales_page_url
    return if sales_page_url.blank?

    "#{Rails.configuration.rsi.endpoint}#{sales_page_url}"
  end

  def sold_at
    ItemPrice.with_shop_links(item_prices.select(&:sell?).sort_by(&:price).uniq(&:location))
  end

  def bought_at
    ItemPrice.with_shop_links(item_prices.select(&:buy?).sort_by(&:price).uniq(&:location))
  end

  def rental_at
    ItemPrice.with_shop_links(item_prices.select(&:rental?).sort_by(&:price).uniq(&:location))
  end

  # The ships this one can be carried by. Twenty-odd models hold every dock that
  # belongs to a ship, so this walks a handful of rows rather than the catalogue.
  #
  # A ship without dimensions of its own is not compared against an envelope --
  # zeroes fit everywhere, and the answer would be confident and wrong -- but it
  # can still be named on a berth, or carry a class, and `Dock#fits?` is where
  # that distinction lives now.
  # Each carrier paired with the dock that takes this ship, so the reader is told
  # whether it is a hangar or a garage rather than only that it fits somewhere.
  def carried_by_with_docks
    # The entries and the named ships decide the answer now, so they are
    # preloaded with the berths rather than fetched per dock per carrier.
    Model.visible.active.with_dock.includes(IMAGE_ATTACHMENT_PRELOAD).where.not(id:)
      .preload({docks: %i[capacities additions]}, {module_docks: [:parent, :capacities, :additions]})
      .filter_map do |carrier|
        dock = carrier.berths.find { |candidate| candidate.fits?(self) }
        {carrier:, dock:} if dock
      end
      .sort_by { |entry| entry[:carrier].name }
  end

  # Every berth this ship can offer, whichever side it comes from. A module
  # berth is conditional -- the Galaxy takes a med bay or a refinery, never both
  # -- and `Dock#model_module_name` is what says so on the way out.
  def berths
    docks.to_a + module_docks.to_a
  end

  def carried_by
    carried_by_with_docks.map { |entry| entry[:carrier] }
  end

  def dock_counts
    docks.includes(:capacities).to_a.group_by { |dock| [dock.display_key, dock.dock_type] }.map do |_key, grouped|
      dock = grouped.first
      DockCount.new(
        dock_size: dock.display_size, dock_type: dock.dock_type, dock_type_label: dock.dock_type_label,
        dock_count: grouped.size, label: dock.display_label
      )
    end
  end

  def variants
    if base_model_id.present?
      Model.where(base_model_id:).where.not(id:).where.not(base_model_id: nil)
    else
      Model.where(rsi_chassis_id:).where.not(id:).where.not(rsi_chassis_id: nil)
    end
  end

  def in_hangar(user)
    return if user.blank?

    user.models.exists?(id)
  end

  def random_image
    images.enabled.background.order(Arel.sql("RANDOM()")).first
  end

  def cargo_label
    scu_label(cargo)
  end

  def scu_label(value)
    return if value.blank? || value.zero?

    number = number_with_precision(
      value,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "SCU"].join(" ")
  end

  def reload(*)
    @cargo_modules_by_slot = @stock_cargo_modules = @module_medical_beds = nil

    super
  end

  # The cargo modules each module slot takes, by slot. Read off the target
  # rather than the reader: the reader builds a relation from the scope even
  # when preloaded, and the scope resolves the served build -- two queries a
  # row on a ship list.
  def cargo_modules_by_slot
    @cargo_modules_by_slot ||= association(:cargo_module_hardpoints).load_target.group_by(&:slot)
      .transform_values { |hardpoints| hardpoints.map(&:model_module) }
  end

  def max_cargo
    (cargo || 0) + cargo_modules_by_slot.values.sum { |modules| modules.map(&:cargo).max }
  end

  def max_cargo_label
    scu_label(max_cargo)
  end

  # The most medical beds of each tier the ship's modules bring, best tier
  # first: for every slot the module with the most of that tier. Read off the
  # target for the same reason as the cargo modules.
  def module_medical_beds
    @module_medical_beds ||= association(:medical_module_hardpoints).load_target.group_by(&:slot).values
      .flat_map { |hardpoints| most_medical_beds(hardpoints.map(&:model_module)) }
      .group_by { |tier| tier[:name] }
      .map { |_name, tiers| tiers.first.merge(beds: tiers.sum { |tier| tier[:beds] }) }
      .sort_by { |tier| tier[:tier] || Float::INFINITY }
  end

  private def most_medical_beds(modules)
    modules.flat_map { |model_module| model_module.medical_beds.to_h.with_indifferent_access[:tiers].to_a }
      .group_by { |tier| tier[:name] }
      .map { |_name, tiers| tiers.max_by { |tier| tier[:beds] } }
  end

  # The cargo modules the ship comes with, by slot. Only asked of the game
  # files when the ship takes a cargo module at all, which few do.
  def stock_cargo_modules
    return {} if cargo_modules_by_slot.empty?

    @stock_cargo_modules ||= ModuleHardpoint.stock_modules(self).filter_map do |slot, model_module_id|
      model_module = cargo_modules_by_slot[slot]&.find { |candidate| candidate.id == model_module_id }

      [slot, model_module] if model_module
    end.to_h
  end

  def stock_cargo
    (cargo || 0) + stock_cargo_modules.values.sum(&:cargo)
  end

  # The ship's own storage container, which the game keeps apart from the cargo
  # grid: it holds personal gear rather than freight, and most ships measure it
  # in fractions of an SCU.
  def personal_inventory_label
    return if personal_inventory.blank? || personal_inventory.zero?

    number = number_with_precision(
      personal_inventory,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "SCU"].join(" ")
  end

  def length_label
    return if length.blank? || length.zero?

    number = number_with_precision(
      length,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def beam_label
    return if beam.blank? || beam.zero?

    number = number_with_precision(
      beam,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def height_label
    return if height.blank? || height.zero?

    number = number_with_precision(
      height,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def extended_length_label
    return if extended_length.blank? || extended_length.zero?

    number = number_with_precision(
      extended_length,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def extended_beam_label
    return if extended_beam.blank? || extended_beam.zero?

    number = number_with_precision(
      extended_beam,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def extended_height_label
    return if extended_height.blank? || extended_height.zero?

    number = number_with_precision(
      extended_height,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def landed_length_label
    return if landed_length.blank? || landed_length.zero?

    number = number_with_precision(
      landed_length,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def landed_beam_label
    return if landed_beam.blank? || landed_beam.zero?

    number = number_with_precision(
      landed_beam,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def landed_height_label
    return if landed_height.blank? || landed_height.zero?

    number = number_with_precision(
      landed_height,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "m"].join(" ")
  end

  def price_label
    return if price.blank? || price.zero?

    number = number_with_precision(
      price,
      precision: 2,
      strip_insignificant_zeros: true
    )

    [number, "aUEC"].join(" ")
  end

  def pledge_price_label
    return if pledge_price.blank? || pledge_price.zero?

    number_to_currency(
      pledge_price,
      precision: 2,
      strip_insignificant_zeros: true
    )
  end

  def to_json(*_args)
    to_jbuilder_json
  end

  def url
    api_v1_model_url(slug:)
  end

  def frontend_url
    frontend_model_url(slug:)
  end

  def hangar_link_slug
    return legacy_slug if legacy_slug.present?

    prefix = "#{manufacturer&.code&.downcase}-"
    slug&.start_with?(prefix) ? slug.delete_prefix(prefix) : slug
  end

  # What the ship cost, a day at a time.
  #
  # Built from the last value recorded on each day rather than from every
  # version, because the loader writes what the store showed at scrape time and
  # scrapes several times a day. 145 of the 381 recorded changes sit on a day
  # that already had one, and 52 are under a dollar -- the 100i went
  # 59.59 -> 65.01 -> 65.00 -> 50.00 inside four hours, which is one price
  # change and three artefacts of currency and rounding.
  #
  # `from` is null on the first day recorded, and `to` is null where the price
  # was taken away. Neither is a price movement.
  #
  # Costs 0.2ms per model: `versions` is indexed on (item_type, item_id), and
  # the JSON is only touched for the rows that survive it.
  def pledge_price_history
    recorded = versions
      .where("object_changes -> 'pledge_price' IS NOT NULL")
      .order(:created_at)
      .pluck(
        :created_at,
        Arel.sql("(object_changes -> 'pledge_price' ->> 0)::numeric"),
        Arel.sql("(object_changes -> 'pledge_price' ->> 1)::numeric")
      )

    per_day = recorded.each_with_object({}) do |(changed_at, _was, price), days|
      days[changed_at.to_date] = [changed_at, price]
    end

    # Seeded from what the first recorded change moved away from, so a ship
    # whose first event was its price being taken away still says what it lost
    # rather than opening on a blank.
    previous = recorded.first&.second

    per_day.filter_map do |_day, (changed_at, price)|
      was = previous
      previous = price

      # A day that ends where the one before it did changed nothing, whatever
      # happened in between -- and that also drops the opening row of a ship
      # whose first recorded event was its price being taken away.
      next if was == price

      {changed_at:, from: was, to: price}
    end
  end

  def last_sale
    sales.recent_first.first
  end

  def sales_count
    sales.count
  end

  # Needs two sales to have a gap at all. Measured start to start, so a long
  # sale does not read as a short wait for the next one.
  def average_days_between_sales
    started_ats = sales.order(:started_at).pluck(:started_at)
    return if started_ats.size < 2

    gaps = started_ats.each_cons(2).map { |before, after| (after - before) / 1.day }

    (gaps.sum / gaps.size).round(1)
  end

  # Public for the writers that skip callbacks, like `MeasureHoloJob`.
  def broadcast_update
    ActionCable.server.broadcast("models", to_jbuilder_hash)
  end

  # The views a crop behind the request is still replacing, named the way the
  # admin API names the media.
  def media_processing
    live_pending_trims.map { |name| name.camelize(:lower) }
  end

  private def pending_trim_settled
    payload = {modelId: id, mediaProcessing: media_processing}

    AdminUser.find_each do |admin_user|
      next unless admin_user.has_access?(:models)

      AdminModelMediaChannel.broadcast_to(admin_user, payload)
    rescue => e
      Rails.logger.error("Model media broadcast failed for #{id} to admin #{admin_user.id}: #{e.message}")
    end
  end

  private def send_new_model_notification
    return if notified?

    Notifications::NewModelJob.perform_async(id)

    ActionCable.server.broadcast("new_model", to_jbuilder_hash)
  end

  # The flag alone says only whether a ship is on sale right now. Turning each
  # flip into a row is what makes "how often" and "how long ago" answerable --
  # and it only works forwards, since nothing recorded the flips before this.
  private def record_sale
    if on_sale?
      sales.create!(started_at: Time.current) unless sales.ongoing.exists?
    else
      sales.ongoing.update_all(ended_at: Time.current, updated_at: Time.current)
    end
  end

  # A ship has no place on this ladder, so carrying a value there is a mistake
  # rather than extra information.
  private def vehicle_size_belongs_to_a_vehicle
    return if vehicle_size.blank? || size == VEHICLE_SIZE

    errors.add(:vehicle_size, :not_a_vehicle)
  end

  private def send_on_sale_notification
    return unless on_sale?
    return if created_at > 24.hours.ago

    Notifications::ModelOnSaleJob.perform_async(id)

    ActionCable.server.broadcast("on_sale", to_jbuilder_hash)
  end

  private def update_slugs
    self.rsi_slug = rsi_name&.parameterize.presence
    if manufacturer&.code.present?
      self.slug = "#{manufacturer.code.downcase}-#{name.parameterize}"
    else
      super
    end
  end

  private def set_last_updated_at
    return if last_updated_at.present?

    self.last_updated_at = Time.zone.now
  end
end
