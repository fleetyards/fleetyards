# frozen_string_literal: true

# A place a rock spawns, with its share of the rocks the place offers that tool.
#
# Asteroid fields have spawn presets but no place of their own on the starmap,
# so `location` is empty for them and `name` is all they have.
class DepositSpawn < ApplicationRecord
  belongs_to :deposit_build
  belongs_to :location, optional: true

  validates :provider_key, presence: true
  validates :share, presence: true
end
