# frozen_string_literal: true

# What the owner can do with one of their loadouts, read either on its own or
# through a ship of its model in their hangar.
module LoadoutEndpoints
  extend ActiveSupport::Concern

  def show
  end

  def update
    return if @vehicle_loadout.update(vehicle_loadout_params)

    render json: ValidationError.new("vehicle_loadout.update", errors: @vehicle_loadout.errors),
      status: :bad_request
  end

  def destroy
    return if @vehicle_loadout.destroy

    render json: ValidationError.new("vehicle_loadout.destroy", errors: @vehicle_loadout.errors),
      status: :bad_request
  end

  def slots
    @loadout_slots = @vehicle_loadout.slots
  end

  def problems
    # What the game fits is right on the ship, whatever a player could fit.
    @item_problems = @vehicle_loadout.system? ? [] : @vehicle_loadout.item_problems
    @item_names = VehicleLoadout.item_names(@item_problems)
  end

  private def save_new_loadout(model_id)
    @vehicle_loadout = current_resource_owner.vehicle_loadouts.new(vehicle_loadout_params.merge(model_id:))

    if @vehicle_loadout.save
      render status: :created
    else
      render json: ValidationError.new("vehicle_loadout.create", errors: @vehicle_loadout.errors),
        status: :bad_request
    end
  end

  private def vehicle_loadout_params
    @vehicle_loadout_params ||= begin
      # The kind is chosen once: a link turned fleetyards loadout, or the
      # other way round, would keep fields the new kind does not allow.
      keys = [:name, :url, :public, :listed, :model_paint_id, {items: [:slot_path, :item_type, :item_id, {crafted: [:blueprint_id, {qualities: %i[position quality]}]}]},
        {power_presets: [:name, {scm: %i[port_path pips]}, {nav: %i[port_path pips]}]}]
      keys << :kind if action_name == "create"
      permitted = params.transform_keys(&:underscore).permit(*keys)

      permitted[:item_list] = permitted.delete(:items) if permitted.key?(:items)
      permitted
    end
  end
end
