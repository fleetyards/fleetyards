# frozen_string_literal: true

# The frame the game stands an item in while it is on a cargo grid, as it does
# missiles and bombs. Several items share one, keyed by its geometry's name.
class CargoFrame < ApplicationRecord
  include ItemViews

  validates :sc_key, presence: true, uniqueness: true

  # A record for every frame an item names, for its renders to go on.
  def self.ensure_all
    keys = Component.where.not(cargo_frame: nil).distinct.pluck(:cargo_frame) |
      ComponentBuild.where.not(cargo_frame: nil).distinct.pluck(:cargo_frame)

    (keys - pluck(:sc_key)).each { |sc_key| create!(sc_key:) }
  end
end
