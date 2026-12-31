# frozen_string_literal: true

class MarkerFleet < ApplicationRecord
  belongs_to :marker
  belongs_to :fleet
end
