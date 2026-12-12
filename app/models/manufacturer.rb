# frozen_string_literal: true

class Manufacturer < ApplicationRecord
  attr_accessor :update_reason, :update_reason_description, :author_id

  # Only an admin action sets `author_id`, so a loader write files nothing. The
  # gate is not tidiness: the UEX sync rewrites all 232 commodities and 1,526 of
  # 4,830 equipment rows a week, and versioning those unconditionally would bury
  # the handful of real edits the way Fleet's touch versions already do.
  has_paper_trail on: %i[update],
    only: %i[
      name long_name short_name code description known_for sc_ref shipyard shipyard_location_id
    ],
    if: ->(record) { record.author_id.present? },
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }
  include ActionView::Helpers::OutputSafetyHelper
  include ActiveStorageVariants
  include AttachmentRansackers
  include LinkedLocations

  paginates_per 24

  # Two pictures, from two sources that must not overwrite each other: `logo`
  # is curated -- an admin uploads it, and RSI's own artwork lands there --
  # while `icon` is the art the game export ships, which the sc_data load
  # follows freely. `icon_path` records where in the export that art came from.
  has_one_attached :logo
  ransack_attachment :logo
  has_one_attached :icon

  has_many :models,
    dependent: :nullify
  has_many :components,
    dependent: :nullify
  has_many :equipment_builds,
    dependent: :nullify
  has_many :model_modules,
    dependent: :nullify

  # Where its ships are built, by the lore; a dedication plaque names it.
  links_location :shipyard, foreign_key: :shipyard_location_id, as: :shipyard_location

  before_save :update_slugs

  DEFAULT_SORTING_PARAMS = "name asc"
  ALLOWED_SORTING_PARAMS = ["name asc", "name desc", "createdAt asc", "createdAt desc"]

  def self.ransackable_attributes(auth_object = nil)
    [
      "code", "code_mapping", "created_at", "description", "id", "id_value", "known_for",
      "logo", "long_name", "name", "rsi_id", "slug", "updated_at"
    ]
  end

  def self.ransackable_associations(auth_object = nil)
    ["components", "models"]
  end

  # Every payload that draws a manufacturer's picture -- a ship, a component, a
  # module, and the hardpoint and loadout trees that nest those several partials
  # deep -- embeds a URL that lives on this row rather than on theirs. A new logo
  # or icon moves nothing those fragments are keyed on, so without this they go
  # on serving the blob that happened to be attached when they were first
  # rendered.
  #
  # One stamp over all the artwork rather than the manufacturer named in each
  # key: the nested cases reach a manufacturer through a collection, sometimes a
  # recursive one, where there is no single record a key could name.
  #
  # Counting as well as taking the maximum is what makes a purge move it --
  # removing a logo leaves the newest remaining blob exactly where it was.
  #
  # Deliberately coarse: any manufacturer's new artwork invalidates all of them.
  # `ScData::Loader::BaseLoader#attach_icon` compares checksums before it writes,
  # so that is a build genuinely reworking an icon or an admin uploading a logo,
  # not every load.
  def self.artwork_version
    Artwork.version ||= begin
      attachments = ActiveStorage::Attachment.where(record_type: polymorphic_name, name: %w[logo icon])

      [attachments.count, attachments.maximum(:created_at)&.to_f]
    end
  end

  def self.with_name
    where.not(name: nil)
  end

  # Both read as a filter, not as a fetch -- no caller touches the association.
  # Joining for them multiplies the manufacturer by its models, which then needs
  # a DISTINCT over all 110 columns of the joined row to undo.
  def self.with_model
    where(id: Model.where.not(manufacturer_id: nil).select(:manufacturer_id))
  end

  def self.with_component
    where(id: Component.where.not(manufacturer_id: nil).select(:manufacturer_id))
  end

  def self.model_filters
    Manufacturer.with_name.with_model.order(name: :asc).all.map(&:to_filter)
  end

  def self.component_filters
    Manufacturer.with_name.with_component.order(name: :asc).all.map(&:to_filter)
  end

  def to_filter
    # The export's art first, the curated logo only where there is none. The
    # export covers roughly five times as many manufacturers, so a list drawn
    # from it is both fuller and visually of one piece -- the curated logo is
    # kept for the ship detail page, where it stands on its own. Not named
    # `icon`: a local by that name would shadow the attachment this reads.
    picture = icon.attached? ? icon : logo
    picture_url = if picture.attached?
      Rails.application.routes.url_helpers.rails_blob_url(picture)
    end

    Filter.new(
      category: "manufacturer",
      label: name_clean,
      icon: picture_url,
      value: slug
    )
  end

  def name_clean
    name&.html_safe
  end

  # The name a ship is known by -- "Drake", "RSI", "MISC" -- as the dedication
  # plaque writes it, and the full name where a manufacturer has no short one.
  def short_name_or_name
    short_name.presence || name
  end

  # Every form a ship name may start with to say who built it, longest first.
  # The game files write whichever is shortest to say -- "Kruger S-65 Stingray"
  # for Kruger Intergalactic, "Argo MOLE" for Argo Astronautics, "RSI
  # Constellation Mk V Centaurus" for Roberts Space Industries.
  def name_prefixes
    [long_name, name, name.to_s.split.first, code].compact_blank.uniq.sort_by { |prefix| -prefix.length }
  end
end
