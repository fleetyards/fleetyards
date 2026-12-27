# frozen_string_literal: true

class ModelPaint < ApplicationRecord
  attr_accessor :update_reason, :update_reason_description, :author_id

  # Only an admin action sets `author_id`, so a loader write files nothing. The
  # gate is not tidiness: the UEX sync rewrites all 232 commodities and 1,526 of
  # 4,830 equipment rows a week, and versioning those unconditionally would bury
  # the handful of real edits the way Fleet's touch versions already do.
  has_paper_trail on: %i[update],
    only: %i[
      name description model_id active hidden on_sale pledge_price
      production_status production_note store_url
    ],
    if: ->(record) { record.author_id.present? },
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }
  include ActiveStorageVariants

  paginates_per 24

  # The importer and the pledge resolver look a paint up by its exact name, so a
  # stray space makes it a different paint to them.
  normalizes :name, with: ->(name) { name.squish }

  belongs_to :model, optional: true, touch: true, counter_cache: true

  # The record the game files carry for this paint, where there is one. Absent
  # says the build does not ship it yet -- FleetYards learns about a paint from
  # the store, which is ahead of the game -- rather than that it was dropped.
  belongs_to :component, optional: true

  # Destroyed one by one, so each ship is touched and its cached payload with it.
  has_many :vehicle_paints, dependent: :destroy
  has_many :vehicles, through: :vehicle_paints
  has_many :vehicle_loadouts, dependent: nil
  before_destroy :strip_from_loadouts
  has_many :picture_vehicles, class_name: "Vehicle", as: :picture, dependent: nil
  before_destroy :drop_as_vehicle_picture
  has_many :item_prices, as: :item, dependent: :destroy

  has_one_attached :store_image
  has_one_attached :rsi_store_image
  has_one_attached :fleetchart_image
  # The ship's renders, in this paint: every view and pose the ship has.
  VIEW_ATTACHMENT_NAMES = Model::FLEETCHART_VIEW_ATTACHMENT_NAMES

  VIEW_ATTACHMENT_NAMES.each { |name| has_one_attached name }

  # What a list of paints carries; one ship's paints carry every view.
  LIST_VIEW_ATTACHMENT_NAMES = %i[
    top_view port_view front_view angled_view
    top_view_colored port_view_colored front_view_colored angled_view_colored
  ].freeze

  DETAIL_VIEW_ATTACHMENT_NAMES = (VIEW_ATTACHMENT_NAMES - LIST_VIEW_ATTACHMENT_NAMES).freeze

  def self.list_attachment_preloads
    detail_only = DETAIL_VIEW_ATTACHMENT_NAMES.map { |name| :"#{name}_attachment" }

    attachment_preloads.reject { |preload| detail_only.include?(preload.keys.first) }
  end

  # The maps that repaint the model's textured holo: base colour, the
  # occlusion/roughness/metallic map that makes a metal paint a metal, and the
  # stencil sheet carrying a paint's own artwork. The lite holo has a smaller
  # atlas, so it is repainted from maps of its own.
  has_one_attached :holo_texture
  has_one_attached :holo_texture_orm
  has_one_attached :holo_texture_stencil
  has_one_attached :holo_texture_lite
  has_one_attached :holo_texture_orm_lite
  has_one_attached :holo_texture_stencil_lite

  # A painted ship is drawn on the fleetchart from its own views, on the same
  # terms as the model's. See Model.
  trim_attachment(*VIEW_ATTACHMENT_NAMES)

  def self.ransackable_attributes(auth_object = nil)
    [
      "active", "created_at",
      "description",
      "hidden", "id", "id_value", "last_updated_at", "model_id", "name",
      "on_sale", "pledge_price", "production_note", "production_status", "rsi_description",
      "rsi_id", "rsi_name", "rsi_slug", "rsi_store_url",
      "slug", "store_images_updated_at",
      "store_url", "updated_at"
    ]
  end

  def self.ransackable_associations(auth_object = nil)
    ["model", "shop_commodities", "vehicle_paints", "vehicles"]
  end

  DEFAULT_SORTING_PARAMS = "name asc"
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc", "createdAt asc", "createdAt desc", "updatedAt asc",
    "updatedAt desc", "model_slug asc", "model_slug desc"
  ]

  before_save :update_slugs

  def self.visible
    where(hidden: false)
  end

  def self.active
    where(active: true)
  end

  def sold_at
    ItemPrice.with_shop_links(item_prices.select(&:sell?).sort_by(&:price).uniq(&:location))
  end

  def bought_at
    ItemPrice.with_shop_links(item_prices.select(&:buy?).sort_by(&:price).uniq(&:location))
  end

  def name_with_model
    "#{model.name} - #{name}"
  end

  private def update_slugs
    super
    self.rsi_slug = generate_slug(rsi_name)
  end

  # The foreign key clears the reference too, but without touching the loadouts
  # and the ships flying them.
  private def strip_from_loadouts
    vehicle_loadouts.find_each do |loadout|
      loadout.update_columns(model_paint_id: nil)
      loadout.touch
    end
  end

  # A polymorphic reference has no foreign key to clear it, and the ships'
  # cached payloads are keyed by their timestamps.
  private def drop_as_vehicle_picture
    picture_vehicles.update_all(picture_type: nil, picture_id: nil, updated_at: Time.current)
  end
end
