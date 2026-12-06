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

  ACTIONS = %w[disintegrate fracture out_of_reach].freeze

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
    arm_ids = ComponentBuild.current(Component.served_source).where(STRUCTURAL_SQL).pluck(:component_id).to_set
    return [] if arm_ids.empty?

    source = ::ScData::Source.current.served_for(HardpointBuild)
    slots = Hardpoint.in_build
      .where(component_id: arm_ids.to_a)
      .or(Hardpoint.in_build.where(id: HardpointBuild.current(source).where(component_id: arm_ids.to_a).select(:hardpoint_id)))
      .includes(build: :component, component: :build)

    arms_by_model_id = slots.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |slot, arms|
      component = slot.facts.component
      next unless component && arm_ids.include?(component.id)

      root = root_of(slot)
      arms[root.id] << component if root.is_a?(Model)
    end

    scope.where(id: arms_by_model_id.keys).order(:name).filter_map do |model|
      salvagers = arms_by_model_id[model.id].map do |arm|
        figures = arm.type_data&.dig("salvage") || {}
        Salvager.new(model:, disintegration: figures["disintegration"], fracture: figures["fracture"])
      end

      salvagers.max_by(&:max_radius)
    end
  end

  def self.salvager_for(model)
    salvagers(Model.where(id: model.id)).first
  end

  private_class_method def self.root_of(slot)
    node = slot
    node = node.parent while node.is_a?(Hardpoint)
    node
  end
end
