# frozen_string_literal: true

# One look a cargo container of one size has in the game. Several commodities
# share a look, and one commodity has a look per size it is packaged in.
#
# Keyed by the name the export gives the look, which the game has no record of.
class CargoContainer < ApplicationRecord
  include ItemViews

  has_many :cargo_container_commodities, dependent: :destroy
  has_many :commodities, through: :cargo_container_commodities

  validates :sc_key, presence: true, uniqueness: true
  validates :name, presence: true
  validates :size, numericality: {greater_than: 0}

  # What can be drawn. A look the export no longer lists is neither a default
  # nor any commodity's, and is left out.
  scope :drawable, -> {
    joins(:holo_textured_attachment)
      .where("cargo_containers.default OR EXISTS (SELECT 1 FROM cargo_container_commodities links WHERE links.cargo_container_id = cargo_containers.id)")
      .with_attached_holo_textured
      .order(:size, default: :desc, sc_key: :asc)
  }

  scope :pictured, -> {
    joins(:angled_view_attachment)
      .with_attached_angled_view
      .with_attached_holo
      .with_attached_holo_textured
      .order(:size, :sc_key)
  }
end
