# frozen_string_literal: true

# What one build of the game says about a place. A ptu build introduces places
# before live has them, which is what makes a place this side of the row
# rather than a column on it.
class LocationBuild < ApplicationRecord
  include NewestBuild

  belongs_to :location

  FACTS = %i[
    name description resources kind body_type game_type
    shown_on_starmap shown_with_parent_only always_shown quantum_travel_destination
    facilities position radius jurisdiction lawful armistice armistice_sphere trespass_areas amenities
  ].freeze

  READ_THROUGH = FACTS

  # Whether a place is an armistice zone as a whole or only in parts.
  ARMISTICE_VALUES = %w[whole partial].freeze

  FILTERABLE = %i[
    name kind
    shown_on_starmap shown_with_parent_only always_shown quantum_travel_destination
  ].freeze

  validates :environment, presence: true
  validates :armistice, inclusion: {in: ARMISTICE_VALUES}, allow_nil: true
  validates :version, presence: true
  validates :location_id, uniqueness: {scope: [:environment, :version]}

  scope :for_source, ->(source = ::ScData::Source.current) {
    where(environment: source.environment)
  }

  newest_build_of :location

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
