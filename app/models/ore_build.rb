# frozen_string_literal: true

# What one build of the game says about an ore.
class OreBuild < ApplicationRecord
  include NewestBuild

  belongs_to :ore

  FACTS = %i[
    name instability resistance optimal_window_midpoint optimal_window_randomness
    optimal_window_thinness explosion_multiplier cluster_factor density
  ].freeze

  validates :environment, presence: true
  validates :version, presence: true
  validates :ore_id, uniqueness: {scope: [:environment, :version]}

  scope :for_source, ->(source = ::ScData::Source.current) {
    where(environment: source.environment)
  }

  newest_build_of :ore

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
