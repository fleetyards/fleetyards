# frozen_string_literal: true

# Where each cargo grid of a ship or module sits, as its hull export says:
# the grid's centre in metres and its turn as a quaternion, in the hull holo's
# frame (glTF, y up), and its size along its own axes -- the values the
# loadout preview serves its grids with. A hold carries the quaternion as its
# `orientation`, since its `rotation` once meant degrees.
#
# A parent with any grid the export does not fully place is placed not at
# all, since one laid out half by the export and half by the tool would
# overlap.
class CargoGridPlacements
  def self.call(grids) = new(grids).call

  def initialize(grids)
    @grids = Array(grids)
  end

  # {hold name => [{"position" => [x, y, z], "orientation" => [x, y, z, w], "size" => [x, y, z]}, ...]}
  #
  # Names are lower-cased, as the loader writes the holds' names, and each lists
  # the grids carrying it in the export's order: a ship whose grids share one
  # name -- the Hull C's eight `Hardpoint_Cargo` -- pairs the holds of that
  # name with them one by one. Grids sharing a name are the same item, so which
  # hold lands on which of them changes nothing.
  def call
    placements = @grids.map { |grid| placement(grid) }
    return {} if placements.empty? || placements.any?(&:nil?)

    top = {}
    nested_own = {}
    nested = {}

    placements.each do |grid, placed|
      name = grid["name"].downcase

      if (nested_name = nested_name(grid))
        (nested_own[name] ||= []) << placed
        (nested[nested_name] ||= []) << placed
      else
        (top[name] ||= []) << placed
      end
    end

    # A grid on a nested port answers to its own name too, unless a grid at the
    # top carries that name.
    nested_own.merge(nested).merge(top)
  end

  private def placement(grid)
    return unless grid.is_a?(Hash) && grid["name"].is_a?(String)

    position = grid["position"]
    rotation = grid["rotation"]
    return unless numbers?(position, 3) && numbers?(rotation, 4)

    size = grid["size"]
    [grid, {"position" => position, "orientation" => rotation, "size" => (size if numbers?(size, 3))}]
  end

  private def numbers?(value, size)
    value.is_a?(Array) && value.size == size && value.all?(Numeric)
  end

  # A grid on a port of a fitted part is loaded as a hold named with the
  # part's port in front, as `hardpoint_lift-cargo_grid`; one deeper in the
  # ship's own loadout keeps its port's name alone. The export does not say
  # which, so a nested grid answers to both.
  private def nested_name(grid)
    parent = grid["parentPort"]
    "#{parent}-#{grid["name"]}".downcase if parent.is_a?(String) && parent.present?
  end
end
