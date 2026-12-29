# frozen_string_literal: true

# Somebody on their way to a beacon, or who was.
class BeaconResponse < ApplicationRecord
  STATES = %w[coming withdrawn declined].freeze

  belongs_to :beacon
  belongs_to :user

  validates :state, inclusion: {in: STATES}

  # Its helper's account is gone; the caller must not go on waiting for them.
  after_destroy_commit -> { beacon&.announce }

  STATES.each { |name| define_method(:"#{name}?") { state == name } }
end
