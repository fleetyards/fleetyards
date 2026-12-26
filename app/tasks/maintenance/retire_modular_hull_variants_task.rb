# frozen_string_literal: true

module Maintenance
  # Takes the ships that are a module of another hull now out of the catalogue:
  # hides them, and turns what still points at them -- wishlisted ships, the
  # craft a bigger ship carries, buy-back upgrades -- into the hull. Loaners
  # follow with the next loaner sync.
  #
  # Run after `ConvertModularHullsTask`. It refuses to run before the live build
  # has the modules. Showing a ship again later does not bring back what was
  # moved. Re-runnable.
  class RetireModularHullVariantsTask < MaintenanceTasks::Task
    report_on ActiveRecord::RecordInvalid

    after_start :retire_models

    def collection
      Vehicle.where(loaner: false, model_id: hulls.flat_map(&:legacy_model_ids))
    end

    def count
      collection.count
    end

    def process(vehicle)
      hulls.each do |hull|
        next if hull.legacy_model_ids.exclude?(vehicle.model_id)

        # A ship saved since the hull became its snub craft has one already.
        Vehicle.where(bundled: true, vehicle_id: vehicle.vehicle_id, model_id: hull.model.id).destroy_all if vehicle.bundled?
        hull.convert(vehicle)
      end
    end

    private def retire_models
      hulls.each do |hull|
        Model.transaction do
          legacy = Model.where(id: hull.legacy_model_ids).to_a
          legacy.each { |model| model.update!(hidden: true) }
          move_snub_crafts(hull)
          move_buyback_upgrades(hull, legacy)
        end
      end
    end

    private def move_snub_crafts(hull)
      ModelSnubCraft.where(snub_craft_id: hull.legacy_model_ids).find_each do |snub_craft|
        model_module = hull.legacy_module(snub_craft.snub_craft)
        existing = ModelSnubCraft.find_by(model_id: snub_craft.model_id, snub_craft_id: hull.model.id)

        if existing
          existing.update!(model_module:) if existing.model_module.nil?
          snub_craft.destroy!
        else
          snub_craft.update!(snub_craft: hull.model, model_module:)
        end
      end
    end

    private def move_buyback_upgrades(hull, legacy)
      rsi_ids = legacy.filter_map(&:rsi_id)
      return if rsi_ids.empty? || hull.model.rsi_id.nil?

      %i[upgrade_from_ship_id upgrade_to_ship_id].each do |column|
        BuybackPledge.where(column => rsi_ids).update_all(column => hull.model.rsi_id)
      end
    end

    private def hulls
      @hulls ||= ::ModularHull.all.each do |hull|
        raise ConvertModularHullsTask::NotLive, "the live build does not have the #{hull.name}'s modules yet" unless hull.live?
      end
    end
  end
end
