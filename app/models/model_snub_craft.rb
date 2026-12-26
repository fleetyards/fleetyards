# frozen_string_literal: true

class ModelSnubCraft < ApplicationRecord
  paginates_per 24

  belongs_to :model, touch: true
  belongs_to :snub_craft,
    class_name: "Model"
  # The module the craft comes with, where its hull takes modules.
  belongs_to :model_module, optional: true

  before_validation -> { self.model_module = nil }, if: -> { snub_craft_id_changed? && !model_module_id_changed? }

  validate :module_fits_snub_craft, if: -> { model_module_id.present? && (model_module_id_changed? || snub_craft_id_changed?) }

  def self.ransackable_attributes(auth_object = nil)
    ["created_at", "id", "model_id", "snub_craft_id", "updated_at"]
  end

  def self.ransackable_associations(auth_object = nil)
    ["model", "snub_craft"]
  end

  private def module_fits_snub_craft
    return if ModuleHardpoint.exists?(model_id: snub_craft_id, model_module_id:)

    errors.add(:model_module, :invalid)
  end
end
