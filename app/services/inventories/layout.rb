# frozen_string_literal: true

module Inventories
  # Where a player stood the crates of an inventory in its 3D view, replaced
  # as a whole: a position left out of the list has none any more.
  #
  # Only the shape is checked here. Whether a spot is inside its hold, free and
  # supported depends on the holds the ship carries at the time it is drawn,
  # which change without anyone touching the layout, so the view checks that
  # and packs whatever no longer fits automatically.
  class Layout
    include ActiveModel::Model

    MAX_PLACEMENTS = 2000
    MAX_CELL = 1000
    MAX_SIZE = 10_000

    attr_reader :placements

    def initialize(inventory:, placements:)
      @inventory = inventory
      @placements = Array(placements)
    end

    def call
      return false unless valid_placements?

      by_position = @placements.group_by { |placement| placement[:position_id] }

      positions = @inventory.positions.where(id: by_position.keys).to_a
      if positions.size != by_position.size
        errors.add(:placements, :invalid)
        return false
      end

      ::ActiveRecord::Base.transaction do
        @inventory.positions.where.not(id: by_position.keys).where.not(placements: []).find_each do |position|
          position.update!(placements: [])
        end

        positions.each do |position|
          position.update!(placements: by_position[position.id].map { |placement| placement.except(:position_id) })
        end
      end

      true
    end

    private def valid_placements?
      if @placements.size > MAX_PLACEMENTS
        errors.add(:placements, :too_long, count: MAX_PLACEMENTS)
        return false
      end

      @placements = @placements.map { |placement| normalize(placement) }

      return true if @placements.all?

      errors.add(:placements, :invalid)
      false
    end

    private def normalize(placement)
      placement = placement.to_h.symbolize_keys
      hold = placement[:hold]
      cells = placement.values_at(:x, :y, :z)
      size = placement[:size]

      return unless placement[:position_id].is_a?(String) && hold.is_a?(String) && hold.size <= 100
      return unless cells.all? { |cell| cell.is_a?(Integer) && cell.between?(0, MAX_CELL) }
      return unless size.is_a?(Integer) && size.between?(1, MAX_SIZE)
      return unless [true, false].include?(placement[:rotated])

      {position_id: placement[:position_id], hold:, x: cells[0], y: cells[1], z: cells[2],
       rotated: placement[:rotated], size:}
    end
  end
end
