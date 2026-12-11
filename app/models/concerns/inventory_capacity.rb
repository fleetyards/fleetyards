# frozen_string_literal: true

# How much a hand-made inventory holds, where somebody said: either the most it
# takes in SCU, or the room it is kept in, in metres, which the 3D view packs
# its stock into the way it packs a ship's hold. With a room, the capacity is
# the whole SCU cells it has room for and nothing else, so the page never shows
# two figures for one inventory. A ship's inventory is its ship's hold and says
# neither.
module InventoryCapacity
  extend ActiveSupport::Concern

  DIMENSIONS = %i[dimension_x dimension_y dimension_z].freeze

  SCU_CELL = ::ScData::CargoFinder::SCU_DIMENSIONS

  included do
    before_validation :capacity_from_room

    validates :capacity_scu, numericality: {only_integer: true, greater_than: 0}, allow_nil: true
    validates(*DIMENSIONS, numericality: {greater_than_or_equal_to: SCU_CELL}, allow_nil: true)
    validates(*DIMENSIONS, presence: true, if: -> { DIMENSIONS.any? { |name| self[name].present? } })
    validates :capacity_scu, *DIMENSIONS, absence: true, if: -> { try(:vehicle?) }
  end

  def dimensions
    return if DIMENSIONS.any? { |name| self[name].blank? }

    {x: dimension_x.to_f, y: dimension_y.to_f, z: dimension_z.to_f}
  end

  # In decimals, as a float's 8.75 / 1.25 can fall a hair short of 7.
  def room_capacity
    return if dimensions.blank?

    DIMENSIONS.map { |name| (self[name].to_d / SCU_CELL.to_d).floor }.reduce(:*)
  end

  def dimensions=(value)
    value = value.to_h.symbolize_keys if value.respond_to?(:to_h)

    self.dimension_x, self.dimension_y, self.dimension_z = value.presence&.values_at(:x, :y, :z)
  end

  private def capacity_from_room
    room = room_capacity
    self.capacity_scu = room if room
  end
end
