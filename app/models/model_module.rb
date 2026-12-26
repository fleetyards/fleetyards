# frozen_string_literal: true

class ModelModule < ApplicationRecord
  include HardpointParent
  include ActiveStorageVariants
  include DerivedCargoHolds
  include LoadoutFittable

  paginates_per 24

  attr_accessor :update_reason, :update_reason_description, :author_id

  has_paper_trail on: %i[update], only: %i[
    min_size max_size component_id cargo cargo_holds
  ], meta: {
    author_id: :author_id,
    reason: :update_reason,
    reason_description: :update_reason_description
  }

  belongs_to :manufacturer, optional: true

  has_many :hardpoints, as: :parent, dependent: :destroy, autosave: true
  has_many :components, through: :hardpoints

  has_many :module_hardpoints,
    dependent: :destroy
  has_many :models, through: :module_hardpoints
  has_many :model_module_package_items, dependent: :destroy
  has_many :model_module_packages, through: :model_module_package_items

  has_many :item_prices, as: :item, dependent: :destroy

  has_many :cargo_holds_db, class_name: "CargoHold", as: :parent, dependent: :destroy
  has_many :docks, as: :parent, dependent: :destroy

  serialize :cargo_holds, coder: YAML
  # The medical beds the module's rooms hold, by tier: `tier` (1 the best),
  # `name` (the game's Hospital, Clinic, Ambulance), `beds`, and `respawn_beds`
  # for the ones a player can respawn at.
  serialize :medical_beds, coder: YAML

  # What each build of the game says about this module. Written alongside the
  # columns, so the reads can move over in their own step.
  has_many :builds, class_name: "ModelModuleBuild", dependent: :destroy
  has_one :build, -> { current }, class_name: "ModelModuleBuild", inverse_of: :model_module

  # The modules a build describes, plus -- while this environment has no build
  # rows at all -- everything. That last clause is the window between this table
  # shipping and its backfill running, and it is asked of the environment rather
  # than of the module for the same reason `Hardpoint.in_build` asks that way: a
  # module retired from a build loses its row for it, and prune_builds drops the
  # older ones, so a per-module version would let a module that left the game
  # quietly reappear.
  #
  # A module with no `sc_key` is never described by a build -- the loader only
  # walks keyed ones -- and has to stay offered regardless: those are the
  # RSI-store modules Fleetyards knows about and the game files do not.
  IN_BUILD_SQL = <<~SQL.squish
    model_modules.sc_key IS NULL
    OR EXISTS (
      SELECT 1 FROM model_module_builds
       WHERE model_module_builds.model_module_id = model_modules.id
         AND model_module_builds.environment = :environment
         AND model_module_builds.version = :version
    )
    OR NOT EXISTS (
      SELECT 1 FROM model_module_builds WHERE model_module_builds.environment = :environment
    )
  SQL

  # The served build, like `Hardpoint.in_build`: read strictly, a ship's module
  # list empties for the whole window between a config bump and its load.
  scope :in_build, ->(source = ::ScData::Source.current.served_for(ModelModuleBuild)) {
    where(sanitize_sql_array([IN_BUILD_SQL, {environment: source.environment, version: source.version}]))
  }

  # The modules that add cargo to a ship, under the conditions the ship page
  # lists its modules. One expression, so the catalogue's and the hangar's SQL
  # and the Ruby that renders them count the same modules.
  def self.carrying_cargo_sql(source = ::ScData::Source.current.served_for(ModelModuleBuild))
    in_build = sanitize_sql_array([IN_BUILD_SQL, {environment: source.environment, version: source.version}])

    "(model_modules.hidden = FALSE AND model_modules.active = TRUE AND model_modules.cargo > 0 AND (#{in_build}))"
  end

  scope :carrying_cargo, -> { where(carrying_cargo_sql) }

  # Any build's beds will do here: `#medical_beds` has the served build's.
  scope :carrying_medical_beds, -> {
    visible.active.in_build.merge(
      where.not(medical_beds: nil).or(where(id: ModelModuleBuild.where.not(medical_beds: nil).select(:model_module_id)))
    )
  }

  # Read through the build, falling back to the column. The column still answers
  # for a module no load has given a build -- an RSI-store module the game files
  # do not name, or one an admin filled in by hand.
  ModelModuleBuild::READ_THROUGH.each do |fact|
    define_method(fact) do
      value = build&.public_send(fact)

      value.nil? ? super() : value
    end
  end

  # From the build alone where there is one: a module without beds in this
  # build has none, rather than the beds another build left on the column.
  def medical_beds
    build ? build.medical_beds : super
  end

  has_one_attached :store_image

  accepts_nested_attributes_for :module_hardpoints, allow_destroy: true

  before_save :update_slugs
  before_save :update_from_hardpoints

  after_save :touch_models

  def self.ransackable_attributes(auth_object = nil)
    [
      "active", "created_at", "description", "hidden", "id", "id_value", "manufacturer_id",
      "name", "pledge_price", "production_status", "slug", "updated_at"
    ]
  end

  def self.ransackable_associations(auth_object = nil)
    [
      "manufacturer", "model_module_packge_items", "model_module_packges", "models",
      "module_hardpoints", "shop_commodities"
    ]
  end

  def self.ordered_by_name
    order(name: :asc)
  end

  def self.visible
    where(hidden: false)
  end

  def self.active
    where(active: true)
  end

  def sold_at
    item_prices.sell.preload(ItemPrice::SHOP_LINK).order(price: :asc).uniq(&:location)
  end

  def bought_at
    item_prices.buy.preload(ItemPrice::SHOP_LINK).order(price: :asc).uniq(&:location)
  end

  def update_from_hardpoints
    set_cargo_from_hardpoints
  end

  def set_cargo_from_hardpoints
    return if cargo_holds.blank? || (cargo.present? && !cargo_holds_change_to_be_saved)

    self.cargo = cargo_holds.sum do |cargo_hold|
      cargo_hold["capacity"]&.to_f || 0
    end

    update_cargo_holds_db
  end

  # The cargo grids of the module's hull export, which lies on the part the
  # module is in the game files. Found by sc_key, whose case differs between
  # the two tables, so a list loads them in one go with `preload_cargo_grid_exports`.
  # The part the module is in the game files, which holds its renders and hull.
  def component
    return @component if defined?(@component)

    @component = sc_key.present? ? Component.find_by("LOWER(sc_key) = ?", sc_key.downcase) : nil
  end

  def cargo_grid_export
    return @cargo_grid_export if defined?(@cargo_grid_export)

    @cargo_grid_export = self.class.cargo_grid_exports([self])[id]
  end

  def measured_cargo_placements
    @measured_cargo_placements ||= CargoGridPlacements.call(cargo_grid_export&.read_attribute(:cargo_grids))
  end

  def self.preload_cargo_grid_exports(model_modules)
    exports = cargo_grid_exports(model_modules)
    model_modules.each { |model_module| model_module.instance_variable_set(:@cargo_grid_export, exports[model_module.id]) }
  end

  def self.cargo_grid_exports(model_modules)
    keys = model_modules.filter_map { |model_module| model_module.sc_key&.downcase }.uniq
    return {} if keys.empty?

    exports = ComponentHardpointTransforms.joins(:component)
      .where("LOWER(components.sc_key) IN (?)", keys)
      .select(:id, Arel.sql("LOWER(components.sc_key) AS component_sc_key"),
        Arel.sql("component_hardpoint_transforms.data -> 'cargo_grids' AS cargo_grids"))
      .index_by(&:component_sc_key)

    model_modules.each_with_object({}) do |model_module, by_module|
      export = exports[model_module.sc_key&.downcase]
      by_module[model_module.id] = export if export
    end
  end

  private def touch_models
    models.update_all(updated_at: Time.zone.now)
  end
end
