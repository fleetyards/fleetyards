# frozen_string_literal: true

# A hull that was a ship per module and is now one ship that takes modules. The
# store and the game make that change at different times, so `live?` says which
# of the two the live game has: before it, a pledge's module names one of the
# old ships; after it, the module belongs to the hull.
class ModularHull
  attr_reader :name

  def self.all
    HangarModuleMapping::HULL_VARIANTS.map { |name, attributes| new(name, **attributes) }
  end

  def self.live
    all.select(&:live?)
  end

  # The old ships that are hidden, each with the hull that replaced it. From
  # then on the old ship's name, page and RSI id stand for the hull. While the
  # old ship is still listed, or the hull not live, it stands for itself.
  def self.retired
    names = HangarModuleMapping::HULL_VARIANTS.flat_map do |name, attributes|
      attributes[:variants].values.pluck(:model_name) - [name]
    end
    hidden = Model.where(hidden: true, name: names).to_a
    return {} if hidden.empty?

    live.flat_map { |hull| hidden.select { |model| hull.legacy_model_ids.include?(model.id) }.map { |model| [model, hull] } }.to_h
  end

  # The hull that replaced the ship, or nil for a ship that stands for itself.
  def self.successor(model)
    retired[model]&.model if model&.hidden?
  end

  def self.predecessors(model)
    retired.filter_map { |legacy, hull| legacy if hull.model == model }
  end

  def initialize(name, sc_key:, variants:)
    @name = name
    @sc_key = sc_key
    @variants = variants
  end

  def variant?(component_name)
    @variants.key?(HangarModuleMapping.normalize(component_name))
  end

  def variant_model_name(component_name)
    @variants.fetch(HangarModuleMapping.normalize(component_name))[:model_name]
  end

  def module_for(component_name)
    key = @variants.dig(HangarModuleMapping.normalize(component_name), :sc_key)
    modules[key.downcase] if key
  end

  def model
    @model ||= Model.find_by(sc_key: @sc_key)
  end

  # All of the modules or none: a load half way through must not leave one
  # variant modular and another a ship of its own.
  def live?
    return @live if defined?(@live)

    @live = model.present? && @variants.values.all? { |variant| modules.key?(variant[:sc_key].downcase) }
  end

  def module_ids
    modules.values.map(&:id)
  end

  # The ships that are a module of this hull now.
  def legacy_model_ids
    legacy_modules.keys
  end

  def legacy_module(model)
    legacy_modules[model.id]
  end

  # Turns one of the old ships into the hull with the module that made it that
  # ship. Everything else on the vehicle stays, and what is bound to the model
  # moves to the hull's counterpart where it has one.
  def convert(vehicle)
    previous_model_id = vehicle.model_id
    model_module = legacy_modules[previous_model_id]
    return if model_module.nil?

    without_versions do
      Vehicle.transaction do
        paints = vehicle.vehicle_paints.includes(:model_paint).to_a
        vehicle.picture = hull_paint(vehicle.picture) if vehicle.picture.is_a?(ModelPaint)
        vehicle.update!(model:)
        paints.each { |paint| move_paint(vehicle, paint) }
        vehicle.vehicle_modules.find_or_create_by!(model_module:)
        move_plans(vehicle, previous_model_id)
      end
    end
  end

  # Gives a hull that has none of its modules the one its pledge lists, else the
  # one the hull was sold with before it took modules.
  def equip(vehicle)
    return if vehicle.model_id != model.id || vehicle.vehicle_modules.exists?(model_module_id: module_ids)

    model_module = pledged_module(vehicle) || stock_module

    without_versions { vehicle.vehicle_modules.create!(model_module:) }
  end

  # By the hull and the build the live game is served from, so modules only a
  # preview build has do not count.
  private def modules
    @modules ||= begin
      source = ScData::Source.default.served_for(ModelModuleBuild)
      keys = @variants.values.map { |variant| variant[:sc_key].downcase }

      ModelModule.where("lower(model_modules.sc_key) IN (?)", keys)
        .where(id: ModuleHardpoint.where(model_id: model&.id).select(:model_module_id))
        .where(id: ModelModuleBuild.where(environment: source.environment, version: source.version).select(:model_module_id))
        .index_by { |model_module| model_module.sc_key.downcase }
    end
  end

  private def legacy_modules
    @legacy_modules ||= Model.where(name: @variants.values.pluck(:model_name)).where.not(id: model.id)
      .to_h { |legacy| [legacy.id, modules[variant_for(legacy.name)[:sc_key].downcase]] }
  end

  private def stock_module
    modules[variant_for(name)[:sc_key].downcase]
  end

  private def variant_for(model_name)
    @variants.values.find { |variant| variant[:model_name] == model_name }
  end

  private def pledged_module(vehicle)
    return if vehicle.rsi_pledge_id.blank?

    HangarPledgeItem.ship_components.where(user_id: vehicle.user_id, rsi_pledge_id: vehicle.rsi_pledge_id)
      .order(:name).pluck(:name).filter_map { |component_name| module_for(component_name) }.first
  end

  private def hull_paint(paint)
    model.paints.find_by("lower(model_paints.name) = ?", paint.name.to_s.downcase)
  end

  private def move_paint(vehicle, paint)
    model_paint = hull_paint(paint.model_paint)
    return if model_paint.nil?

    vehicle.vehicle_paints.find_or_create_by!(model_paint:) do |moved|
      moved.assign_attributes(paint.slice(:rsi_pledge_id, :rsi_pledge_synced_at))
    end
  end

  # A plan keeps the ship each vehicle was, and reads any other as a change the
  # owner made.
  private def move_plans(vehicle, previous_model_id)
    [HangarPlanMelt, HangarPlanVehicleMark].each do |plan_record|
      plan_record.where(vehicle_id: vehicle.id, model_id: previous_model_id).update_all(model_id: model.id)
    end
    HangarPlanAcquisition.where(source_vehicle_id: vehicle.id, start_model_id: previous_model_id)
      .update_all(start_model_id: model.id)
  end

  private def without_versions(&)
    PaperTrail.request(enabled: false, &)
  end
end
