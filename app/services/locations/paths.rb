# frozen_string_literal: true

module Locations
  # Each place with the places it lies in, nearest first, so a map can show it
  # on whatever it draws of them. One query per level up rather than one per
  # place and level.
  class Paths
    def initialize(locations)
      @locations = locations.compact.uniq
    end

    def call
      known = @locations.index_by(&:id)
      parent_ids = @locations.map(&:parent_id)

      loop do
        missing = parent_ids.compact.uniq - known.keys
        break if missing.empty?

        found = Location.where(id: missing).to_a
        break if found.empty?

        found.each { |location| known[location.id] = location }
        parent_ids = found.map(&:parent_id)
      end

      @locations.to_h { |location| [location.id, chain(location, known)] }
    end

    private def chain(location, known)
      ids = []
      current = location

      while current && ids.exclude?(current.id)
        ids << current.id
        current = known[current.parent_id]
      end

      ids
    end
  end
end
