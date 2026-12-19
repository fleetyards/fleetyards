# frozen_string_literal: true

module Maintenance
  # Moves hangars onto hulls that became one ship with modules: each ship that is
  # a module now becomes the hull with that module, and a hull without any gets
  # the one its pledge lists, else the one it was sold with.
  #
  # Run once, after the live build with the modules has loaded. It refuses to run
  # earlier, since there would be no modules to give. Wishlisted ships are left
  # as they are.
  #
  # Re-runnable, and no `dry_run` attribute -- one defaulting to true makes a
  # console run roll back silently while still reporting "succeeded". What a run
  # would touch is its `count`.
  class ConvertModularHullsTask < MaintenanceTasks::Task
    NotLive = Class.new(StandardError)

    # One vehicle an older rule left invalid must not stop the rest.
    report_on ActiveRecord::RecordInvalid

    def collection
      model_ids = hulls.flat_map { |hull| [hull.model.id, *hull.legacy_model_ids] }
      equipped = VehicleModule.where.not(vehicle_id: nil).where(model_module_id: hulls.flat_map(&:module_ids))

      Vehicle.purchased.where(loaner: false, bundled: false, model_id: model_ids)
        .where.not(id: Vehicle.where(id: equipped.select(:vehicle_id), model_id: hulls.map { |hull| hull.model.id }).select(:id))
    end

    def count
      collection.count
    end

    def process(vehicle)
      hulls.each do |hull|
        hull.convert(vehicle)
        hull.equip(vehicle)
      end
    end

    private def hulls
      @hulls ||= ::ModularHull.all.each do |hull|
        raise NotLive, "the live build does not have the #{hull.name}'s modules yet" unless hull.live?
      end
    end
  end
end
