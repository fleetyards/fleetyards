# frozen_string_literal: true

# How much of a rock one ore makes up, as the share range the game rolls from.
class DepositOre < ApplicationRecord
  belongs_to :deposit_build
  belongs_to :ore

  scope :current, ->(source = ::Deposit.served_source) {
    joins(:deposit_build).merge(::DepositBuild.current(source))
  }

  validates :min_percentage, presence: true
  validates :max_percentage, presence: true
end
