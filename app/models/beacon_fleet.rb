# frozen_string_literal: true

class BeaconFleet < ApplicationRecord
  belongs_to :beacon
  belongs_to :fleet
end
