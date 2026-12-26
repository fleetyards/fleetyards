# frozen_string_literal: true

require "test_helper"

class ModelMedicalBedsTest < ActiveSupport::TestCase
  TIERS = {"Hospital" => 1, "Clinic" => 2, "Ambulance" => 3}.freeze

  setup do
    @model = create(:model)
  end

  test "module beds count the best module of every slot, tier by tier" do
    %w[left right].each do |slot|
      fit(slot, {"Hospital" => 1})
      fit(slot, {"Clinic" => 2})
      fit(slot, {"Ambulance" => 3})
    end

    assert_equal [[1, "Hospital", 2], [2, "Clinic", 4], [3, "Ambulance", 6]], module_beds
  end

  test "a module that brings several tiers brings all of them" do
    fit("center", {"Ambulance" => 3, "Clinic" => 3, "Hospital" => 2})

    assert_equal [[1, "Hospital", 2], [2, "Clinic", 3], [3, "Ambulance", 3]], module_beds
  end

  test "a hidden module brings none" do
    fit("center", {"Clinic" => 1}, hidden: true)

    assert_empty module_beds
  end

  test "the served build decides, not what another environment left on the column" do
    model_module = fit("center", {"Clinic" => 1})
    create(:model_module_build, model_module:, environment: ScData::Source.environment, version: ScData::Source.version, medical_beds: beds({"Hospital" => 1}))
    assert_equal [[1, "Hospital", 1]], module_beds

    model_module.builds.sole.update!(medical_beds: nil)
    assert_empty module_beds
  end

  test "a list reads the module beds without a query per ship" do
    fit("center", {"Clinic" => 1})
    other = create(:model)
    fit("center", {"Hospital" => 1}, model: other)

    models = Model.where(id: [@model.id, other.id]).includes(Model.rendered_associations).to_a

    assert_no_queries { assert_equal [1, 1], models.map { |model| model.module_medical_beds.size } }
  end

  private def module_beds
    Model.find(@model.id).module_medical_beds.map { |tier| tier.values_at(:tier, :name, :beds) }
  end

  private def fit(slot, tiers, model: @model, **)
    create(:model_module, medical_beds: beds(tiers), **).tap do |model_module|
      create(:module_hardpoint, model:, model_module:, slot:)
    end
  end

  private def beds(tiers)
    {"tiers" => tiers.map { |name, count| {"tier" => TIERS[name], "name" => name, "beds" => count} }, "respawn_beds" => tiers.values.sum}
  end
end
