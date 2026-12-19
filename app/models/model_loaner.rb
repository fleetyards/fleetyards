# frozen_string_literal: true

class ModelLoaner < ApplicationRecord
  paginates_per 24

  belongs_to :model, touch: true
  belongs_to :loaner_model, class_name: "Model"
  # The module the loaner comes with, where its hull takes modules.
  belongs_to :model_module, optional: true

  before_validation -> { self.model_module = nil }, if: -> { loaner_model_id_changed? && !model_module_id_changed? }

  def self.ransackable_attributes(auth_object = nil)
    ["created_at", "hidden", "id", "loaner_model_id", "model_id", "updated_at"]
  end

  def self.ransackable_associations(auth_object = nil)
    ["loaner_model", "model"]
  end
end
