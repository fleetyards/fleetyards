# frozen_string_literal: true

# Somebody on their way to a beacon, or who was.
class BeaconResponse < ApplicationRecord
  STATES = %w[coming withdrawn declined].freeze

  belongs_to :beacon
  belongs_to :user

  validates :state, inclusion: {in: STATES}

  STATES.each { |name| define_method(:"#{name}?") { state == name } }
end
