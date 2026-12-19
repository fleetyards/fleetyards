# frozen_string_literal: true

module ModularHullHelper
  # The MPUV's modules as the live build's load leaves them, by variant.
  def create_mpuv_modules(hull)
    hull.update!(sc_key: "argo_mpuv_1t")
    source = ScData::Source.default

    {"1C" => "CargoPod", "1P" => "PassengerPod", "1T" => "CargoGrid"}.to_h do |variant, part|
      model_module = create(:model_module, name: "MPUV-#{variant} Module", sc_key: "ARGO_MPUV_Module_#{variant}_#{part}")
      create(:module_hardpoint, model: hull, model_module:, slot: "hardpoint_module")
      create(:model_module_build, model_module:, environment: source.environment, version: source.version)
      [variant, model_module]
    end
  end
end
