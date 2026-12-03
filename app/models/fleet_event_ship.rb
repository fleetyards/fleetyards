# frozen_string_literal: true

class FleetEventShip < ApplicationRecord
  belongs_to :fleet_event_team, touch: true
  belongs_to :model, optional: true
  belongs_to :source_ship, class_name: "MissionShip", optional: true
  # The ship itself when the spot came from a flight or a Task Force.
  belongs_to :vehicle, optional: true
  has_many :fleet_event_slots, as: :slottable, dependent: :destroy
  has_many :fleet_event_ship_models, dependent: :destroy
  has_many :allowed_models, through: :fleet_event_ship_models, source: :model

  delegate :fleet_event, to: :fleet_event_team

  default_scope -> { order(position: :asc) }

  FILTER_ATTRIBUTES = %i[classification foci min_size max_size min_crew min_cargo].freeze

  # Matched against a ship's own by equality, so a slot has to be spelled the
  # way the catalogue spells it.
  normalizes :classification, with: ->(value) { ::Model.normalize_value_for(:classification, value) }
  normalizes :foci, with: ->(value) { ::Model.ordered_foci(value) }

  validates :classification, inclusion: {in: ::Model::CLASSIFICATIONS}, allow_nil: true
  include FociList

  # Asking for another kind of ship lets go of the one it named.
  before_save :release_vehicle, if: -> { vehicle_id.present? && will_save_change_to_model_id? && vehicle&.model_id != model_id }

  validate :model_or_filter_required
  validate :model_must_be_in_game
  validate :allowed_models_must_be_in_game

  def strict?
    model_id.present?
  end

  # A hand-picked set of models rather than criteria: the spot takes any one of
  # them, so a signup matches if its ship is in the list.
  def listed?
    fleet_event_ship_models.any?
  end

  def filtered?
    FILTER_ATTRIBUTES.any? { |attr| self[attr].present? }
  end

  def display_title
    title.presence || (vehicle.name.presence if vehicle&.name_visible?) || model&.name || I18n.t("labels.fleet_event_ship.placeholder", default: "Unspecified Ship")
  end

  private def release_vehicle
    self.vehicle_id = nil
  end

  private def model_or_filter_required
    return if strict? || listed? || filtered?

    errors.add(:base, :model_or_filter_required)
  end

  private def model_must_be_in_game
    return if model.blank?
    return if model.in_game?

    errors.add(:model_id, :must_be_in_game)
  end

  # The same bar the single model has to clear: a spot cannot ask for a ship that
  # is not in the game yet, however it names it.
  #
  # Read through the join rows rather than through allowed_models: a has_many
  # :through on an unsaved parent queries the database and so comes back empty,
  # which let a new spot list a concept ship unchecked.
  private def allowed_models_must_be_in_game
    return if fleet_event_ship_models.map(&:model).compact.all?(&:in_game?)

    errors.add(:allowed_model_ids, :must_be_in_game)
  end
end
