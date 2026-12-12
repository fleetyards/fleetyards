# frozen_string_literal: true

# What one build of the game says about a kind of rock: the ores it holds and
# where it spawns.
class DepositBuild < ApplicationRecord
  include NewestBuild

  belongs_to :deposit

  has_many :deposit_ores,
    -> { order(:position) },
    inverse_of: :deposit_build, dependent: :destroy

  has_many :spawns,
    -> { order(share: :desc) },
    class_name: "DepositSpawn", inverse_of: :deposit_build, dependent: :destroy

  FACTS = %i[name category setting scu_min scu_max mass_min mass_max decay_per_mass].freeze

  # The tool a rock is mined with.
  CATEGORIES = %w[ship vehicle hand].freeze

  # Where a ship rock lies; hand and vehicle rocks are not filed either way.
  SETTINGS = %w[asteroid surface].freeze

  validates :environment, presence: true
  validates :version, presence: true
  validates :deposit_id, uniqueness: {scope: [:environment, :version]}
  validates :category, inclusion: {in: CATEGORIES}
  validates :setting, inclusion: {in: SETTINGS}, allow_nil: true

  scope :for_source, ->(source = ::ScData::Source.current) {
    where(environment: source.environment)
  }

  newest_build_of :deposit

  scope :current, ->(source = ::ScData::Source.current) {
    where(environment: source.environment, version: source.version)
  }

  def self.retained_versions(environment, keep: ::ScData::Source.builds_retained(environment))
    where(environment:)
      .group(:version)
      .minimum(:created_at)
      .sort_by { |_version, first_seen| first_seen }
      .last(keep)
      .map(&:first)
  end
end
