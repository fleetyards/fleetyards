# frozen_string_literal: true

# How much a hand-made inventory holds, where somebody said: a most it takes in
# SCU, and the floor and height of the room it is kept in, in metres, which the
# 3D view packs its stock into the way it packs a ship's hold. A ship's
# inventory is its ship's hold and says neither.
module InventoryCapacity
  extend ActiveSupport::Concern

  DIMENSIONS = %i[dimension_x dimension_y dimension_z].freeze

  included do
    validates :capacity_scu, numericality: {only_integer: true, greater_than: 0}, allow_nil: true
    validates(*DIMENSIONS, numericality: {greater_than: 0}, allow_nil: true)
    validates(*DIMENSIONS, presence: true, if: -> { DIMENSIONS.any? { |name| self[name].present? } })
    validates :capacity_scu, *DIMENSIONS, absence: true, if: -> { try(:vehicle?) }
  end

  def dimensions
    return if DIMENSIONS.any? { |name| self[name].blank? }

    {x: dimension_x.to_f, y: dimension_y.to_f, z: dimension_z.to_f}
  end

  def dimensions=(value)
    value = value.to_h.symbolize_keys if value.respond_to?(:to_h)

    self.dimension_x, self.dimension_y, self.dimension_z = value.presence&.values_at(:x, :y, :z)
  end
end
