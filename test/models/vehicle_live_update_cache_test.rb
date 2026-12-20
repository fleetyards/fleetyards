# frozen_string_literal: true

require "test_helper"

class VehicleLiveUpdateCacheTest < ActiveSupport::TestCase
  setup do
    @previous_cache = Rails.cache
    @previous_store = ActionController::Base.cache_store
    @previous_caching = ActionController::Base.perform_caching
    Rails.cache = ActionController::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
    ActionController::Base.perform_caching = true
  end

  teardown do
    Rails.cache = @previous_cache
    ActionController::Base.cache_store = @previous_store
    ActionController::Base.perform_caching = @previous_caching
  end

  {
    modelModuleIds: [:vehicle_modules, :model_module],
    modelPaintIds: [:vehicle_paints, :model_paint],
    modelUpgradeIds: [:vehicle_upgrades, :model_upgrade]
  }.each do |key, (join, addon_name)|
    test "a #{addon_name} added along with an edit is in the ship as it is cached" do
      vehicle = Vehicle.find(create(:vehicle, model: create(:model)).id)
      addon = (addon_name == :model_paint) ? create(:model_paint, model: vehicle.model) : create(addon_name)
      vehicle.public_send(addon_name.to_s.pluralize).load

      Vehicle.transaction do
        vehicle.update!(name: "Shuttle")
        vehicle.public_send(join).create!(addon_name => addon)
      end

      assert_equal [addon.id], Vehicle.find(vehicle.id).to_jbuilder_hash[key.to_s]
    end
  end
end
