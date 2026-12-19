# frozen_string_literal: true

# Which salvage ships can work which hulls, and how long one pass takes.
#
# A salvager's structural controller names the largest radius it can grind down
# whole (disintegration) and the largest it can break apart first (fracture),
# each with a time per metre of radius. The game measures a hull by the sphere
# around its bounding box, so a hull's radius is half the box's diagonal.
class SalvageReach
  STRUCTURAL_SQL = <<~SQL.squish
    type_data -> 'salvage' -> 'disintegration' IS NOT NULL
    OR type_data -> 'salvage' -> 'fracture' IS NOT NULL
  SQL

  Salvager = Data.define(:model, :disintegration, :fracture) do
    def max_radius
      [disintegration&.dig("max_radius"), fracture&.dig("max_radius")].compact.max.to_f
    end

    # One pass over a hull of this radius: ground down whole where it fits,
    # broken apart where only the fracture field reaches, else out of reach.
    def reach(radius)
      if fits?(disintegration, radius)
        Reach.new(action: "disintegrate", seconds: seconds(disintegration, radius))
      elsif fits?(fracture, radius)
        Reach.new(action: "fracture", seconds: seconds(fracture, radius))
      else
        Reach.new(action: "out_of_reach", seconds: nil)
      end
    end

    private def fits?(figures, radius)
      max = figures&.dig("max_radius")
      max.present? && radius <= max.to_f && radius >= figures.fetch("min_radius", 0).to_f
    end

    private def seconds(figures, radius)
      time = figures["time_per_metre"]
      (radius * time.to_f).round(1) if time.present?
    end
  end

  Reach = Data.define(:action, :seconds)

  # What a salvager puts in its hold, and the form of it a terminal pays for:
  # the grindings of a disintegrated hull sell nowhere until refined.
  Material = Data.define(:source, :commodity, :sold)

  MATERIAL_SOURCES = %w[disintegration scraping].freeze

  RMC_KEY = "items_commodities_type_rmc"

  FILLER_SQL = "type_data -> 'salvage' -> 'crates' IS NOT NULL"

  ACTIONS = %w[disintegrate fracture out_of_reach].freeze

  DIMENSIONS = %i[sc_length sc_beam sc_height length beam height].freeze

  # Half the bounding-box diagonal, from the game-file dimensions where the
  # loader wrote all three, else from the curated ones. The curated figures
  # are sometimes a deliberate pick -- the Hull C is listed expanded -- while the
  # game sizes the wreck by its own geometry.
  def self.hull_radius(model)
    dimensions = [model.sc_length, model.sc_beam, model.sc_height]
    dimensions = [model.length, model.beam, model.height] unless dimensions.all? { |value| value.to_f.positive? }
    return unless dimensions.all? { |value| value.to_f.positive? }

    (Math.sqrt(dimensions.sum { |value| value.to_f**2 }) / 2).round(2)
  end

  # Every visible ship that carries a structural salvage controller, with the
  # figures of its strongest arm.
  def self.salvagers(scope = Model.visible.active)
    arm_ids = ComponentBuild.current(Component.served_source).where(STRUCTURAL_SQL).pluck(:component_id)
    return [] if arm_ids.empty?

    model_arms = mounted_on_models(arm_ids)
    arms = Component.where(id: model_arms.values.flatten.uniq).includes(:build, :last_build).index_by(&:id)

    scope.where(id: model_arms.keys).order(:name).filter_map do |model|
      salvagers = model_arms[model.id].filter_map { |arm_id| arms[arm_id] }.map do |arm|
        figures = arm.type_data&.dig("salvage") || {}
        Salvager.new(model:, disintegration: figures["disintegration"], fracture: figures["fracture"])
      end

      salvagers.max_by(&:max_radius)
    end
  end

  # { salvager model id => [Material] }: the arm's disintegration resource,
  # and RMC for a ship whose filler stations pack what its heads scrape.
  def self.materials(salvagers)
    names = salvagers.filter_map { |salvager| salvager.disintegration&.dig("resource") }.uniq
    commodities = Commodity.current_version
      .where(name: names).or(Commodity.current_version.where(sc_key: RMC_KEY))
      .includes(:item_prices, refines_into: :item_prices)
      .order(:id)
    current_refined = Commodity.current_version.where(id: commodities.filter_map(&:refines_into_id)).pluck(:id).to_set
    by_name = commodities.group_by(&:name).transform_values(&:first)
    rmc = commodities.find { |commodity| commodity.sc_key == RMC_KEY }
    scrapers = scraping_model_ids

    material = lambda do |source, commodity|
      refined = commodity.refines_into if current_refined.include?(commodity.refines_into_id)
      sold = (commodity.buy_price.nil? && refined) || commodity
      Material.new(source:, commodity:, sold:)
    end

    salvagers.to_h do |salvager|
      resource = by_name[salvager.disintegration&.dig("resource")]
      materials = []
      materials << material.call("disintegration", resource) if resource
      materials << material.call("scraping", rmc) if rmc && scrapers.include?(salvager.model.id)

      [salvager.model.id, materials]
    end
  end

  def self.salvager_for(model)
    salvagers(Model.where(id: model.id)).first
  end

  private_class_method def self.scraping_model_ids
    filler_ids = ComponentBuild.current(Component.served_source).where(FILLER_SQL).pluck(:component_id)
    return Set.new if filler_ids.empty?

    mounted_on_models(filler_ids).keys.to_set
  end

  # { model id => [arm component ids] } for the slots of the served build that
  # hold one of the arms. Read off the served build rows rather than through
  # `Hardpoint#build`, which answers for the configured build and comes back
  # empty while the served one lags behind it.
  private_class_method def self.mounted_on_models(arm_ids)
    source = ::ScData::Source.current.served_for(HardpointBuild)
    slot_arms = HardpointBuild.current(source).where(component_id: arm_ids).pluck(:hardpoint_id, :component_id)
    slot_arms += Hardpoint.in_build(source)
      .where(component_id: arm_ids)
      .where.not(id: HardpointBuild.current(source).select(:hardpoint_id))
      .pluck(:id, :component_id)

    roots = roots_of(slot_arms.map(&:first))

    slot_arms.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |(slot_id, arm_id), models|
      model_id = roots[slot_id]
      models[model_id] << arm_id if model_id
    end
  end

  # { slot id => model id }, one query per level of nesting rather than per slot.
  private_class_method def self.roots_of(slot_ids)
    pending = slot_ids.to_h { |id| [id, id] }
    roots = {}

    until pending.empty?
      parents = Hardpoint.where(id: pending.values.uniq).pluck(:id, :parent_type, :parent_id).to_h { |id, type, parent_id| [id, [type, parent_id]] }

      pending = pending.each_with_object({}) do |(slot_id, node_id), next_level|
        type, parent_id = parents[node_id]
        case type
        when "Hardpoint" then next_level[slot_id] = parent_id
        when "Model" then roots[slot_id] = parent_id
        end
      end
    end

    roots
  end
end
