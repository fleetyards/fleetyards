# frozen_string_literal: true

# What the game sync last reported about the player: the aUEC balance, the
# tracked contract and the place their last flight ended. Only ever shown to
# the owner.
class UserGameState < ApplicationRecord
  CONTRACT_KEYS = %w[
    contract_id title giver_name current_objective objectives_completed objectives_total ends_at
  ].freeze

  belongs_to :user
  belongs_to :last_location, class_name: "Location", optional: true

  validates :uec_balance, numericality: {only_integer: true, greater_than_or_equal_to: 0}, allow_nil: true
end
