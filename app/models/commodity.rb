# frozen_string_literal: true

class Commodity < ApplicationRecord
  attr_accessor :update_reason, :update_reason_description, :author_id

  # Only an admin action sets `author_id`, so a loader write files nothing. The
  # gate is not tidiness: the UEX sync rewrites all 232 commodities and 1,526 of
  # 4,830 equipment rows a week, and versioning those unconditionally would bury
  # the handful of real edits the way Fleet's touch versions already do.
  has_paper_trail on: %i[update],
    only: %i[uex_id uex_code sc_key sc_ref],
    if: ->(record) { record.author_id.present? },
    # `version` is a column here that nothing maintains -- the builds answer for
    # the version -- and paper_trail claims that name for its own accessor unless
    # told otherwise.
    # Component already carries this rename for the same reason.
    version: :paper_trail_version,
    versions: {name: :paper_trail_versions},
    meta: {
      author_id: :author_id,
      reason: :update_reason,
      reason_description: :update_reason_description
    }
  include ActiveStorageVariants
  include AttachmentRansackers
  include ItemPriceConcern
  include ScDataVersioned
  include FactsOnBuilds

  paginates_per 48
  per_page_steps PageSizes.up_to(max_per_page)

  has_many :fleet_inventory_items, as: :item, dependent: :nullify
  has_many :inventory_items, as: :item, dependent: :nullify
  has_many :cart_items, as: :item, dependent: :delete_all
  has_many :trade_routes, dependent: :delete_all
  has_many :ores, dependent: :nullify, inverse_of: :commodity
  has_many :cargo_container_commodities, dependent: :delete_all
  has_many :cargo_containers, through: :cargo_container_commodities

  # What each build of the game says about this commodity.
  has_many :builds, class_name: "CommodityBuild", dependent: :destroy
  # The build we are being served from, which is the configured one unless its
  # load has not run yet. `current` on its own means *exactly* the configured
  # build and has to keep meaning that -- `ScData::CheckJob` asks it whether the
  # new build has landed -- so the resolution happens here instead.
  #
  # Without it this association is empty for every row during that window, and
  # `retired?`, which is `build.blank?`, told every reader that everything in
  # the catalogue was no longer in the game.
  has_one :build, -> { current(::ScData::Source.current.served) }, class_name: "CommodityBuild", inverse_of: :commodity

  # The newest build of this environment that still describes the commodity,
  # which is what a record the export dropped falls back to. Without it a retired
  # commodity would read as nameless, and an inventory item pointing at one has
  # to resolve to something.
  has_one :last_build,
    -> { newest },
    class_name: "CommodityBuild", inverse_of: :commodity

  facts_on_builds CommodityBuild

  # Whether the build we are on describes this commodity, rather than whether the
  # version string on the row still matches it. An exists check rather than a
  # join, so nothing fans out and `currentVersion=false` stays the plain table.
  scope :current_version, ->(flag = true, source = ::ScData::Source.current) {
    if ActiveModel::Type::Boolean.new.cast(flag)
      where(id: CommodityBuild.current(served_source(source)).select(:commodity_id))
    else
      all
    end
  }

  # The build a filter resolves against, joined as `commodity_facts`. Two shapes
  # behind one alias, so a ransacker stays a single static expression either way.
  #
  # An inner join to the build we are on *is* `current_version`, so no column
  # fallback is needed on this path -- and leaving it out is what keeps the
  # filter on an indexed column. `COALESCE(build, column)` spans two tables, so
  # no index applies and every row has to be touched: measured on equipment when
  # this was first built the wrong way, 5.18ms against 0.13ms.
  def self.current_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      INNER JOIN commodity_builds AS commodity_facts
        ON commodity_facts.commodity_id = commodities.id
       AND commodity_facts.environment = ?
       AND commodity_facts.version = ?
    SQL
  end

  # Everything: rows only an older build describes, and rows no load ever did,
  # which have no facts to filter on.
  def self.all_facts_join(source)
    facts = CommodityBuild::FILTERABLE.map { |fact| "b.#{fact}" }.join(", ")

    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      LEFT JOIN (
        SELECT c.id AS commodity_id, #{facts}
        FROM commodities c
        LEFT JOIN (
          SELECT DISTINCT ON (commodity_id) *
          FROM commodity_builds
          WHERE environment = ?
          ORDER BY commodity_id, (version = ?) DESC, created_at DESC
        ) b ON b.commodity_id = c.id
      ) AS commodity_facts ON commodity_facts.commodity_id = commodities.id
    SQL
  end

  # One fact, off whichever build the join supplied. Referencing the alias
  # without `with_facts` raises rather than returning the wrong rows, which is
  # the failure mode to want here -- ransack drops a condition it cannot place
  # without saying a word.
  def self.fact_sql(fact)
    Arel.sql("commodity_facts.#{fact}")
  end

  # Not in the build we are on. Said out loud in the API, which until now offered
  # a commodity the export had dropped as though it were current.
  def retired?
    build.blank?
  end

  # Rails defines the `?` spelling off a column, and these are ignored ones.
  def counted?
    counted.present?
  end

  def consumable?
    consumable.present?
  end

  # The refined good this one becomes, and the raw forms that become it. Three
  # of the construction material forms share a target, so the reverse is a
  # collection rather than a pair.
  belongs_to :refines_into, class_name: "Commodity", optional: true
  has_many :refined_from, class_name: "Commodity",
    foreign_key: :refines_into_id, inverse_of: :refines_into, dependent: :nullify

  # Named as every other catalogue names its picture, so a ledger entry
  # pointing at a commodity draws it through the same fallback that already
  # gives a component its artwork.
  has_one_attached :store_image
  ransack_attachment :store_image

  before_save :update_slugs

  validates :sc_key, uniqueness: true, allow_nil: true

  # Mirrors the displayType keys the game files ship. Stored as a string rather
  # than an enum so a type added in a future build loads instead of raising.
  TYPES = %w[
    agricultural_supply alloy consumer_goods drink food gas hpmc manmade
    medical_supply metal military_supply mineral natural nonmetals plasma_fuel
    processed_goods quantum_fuel rmc scrap vice waste
  ].freeze

  DEFAULT_SORTING_PARAMS = ["name asc"]

  # `buyPrice` and `sellPrice` are the best of each direction across every
  # terminal -- the best-paid buy-back, the cheapest sale -- which
  # `ItemPriceConcern` already exposes as a scalar subquery, one row per
  # commodity, so ordering needs no `distinct` to undo a join.
  #
  # Half the catalogue is priced nowhere, and `MAX()`/`MIN()` over no rows is NULL, so
  # those sort last ascending and first descending. Sorting is not filtering:
  # an unpriced commodity stays in the list either way, at the end of it.
  ALLOWED_SORTING_PARAMS = [
    "name asc", "name desc",
    "commodityType asc", "commodityType desc",
    "buyPrice asc", "buyPrice desc",
    "sellPrice asc", "sellPrice desc",
    "createdAt asc", "createdAt desc",
    "updatedAt asc", "updatedAt desc"
  ]

  def self.ransackable_attributes(_auth_object = nil)
    %w[id name slug commodity_type description sc_key uex_code store_image created_at updated_at] +
      ItemPriceConcern::RANSACKABLE_ATTRIBUTES
  end

  def self.ransackable_associations(_auth_object = nil)
    []
  end

  # Filtering and sorting read the build. Each of these shadows a real column of
  # the same name -- a ransacker wins over a column -- so every query parameter
  # keeps working untouched, with no API and no frontend change.
  CommodityBuild::FILTERABLE.each do |fact|
    ransacker(fact) { Commodity.fact_sql(fact) }
  end

  # Read off the build table rather than through the rows: the builds we are on
  # *are* the current catalogue, so this needs neither the join nor
  # `current_version` and stays a single index scan.
  # The served build, or the filter offers nothing at all while a configured
  # build waits for its load -- the same empty select the component facets had.
  def self.commodity_types(source = ::ScData::Source.current.served)
    CommodityBuild.current(source)
      .where.not(commodity_type: nil)
      .distinct
      .order(:commodity_type)
      .pluck(:commodity_type)
  end

  def self.type_filters
    commodity_types.map do |item|
      Filter.new(
        category: "commodity_type",
        label: I18n.t("filter.commodity.commodity_type.items.#{item}", default: item.titleize),
        value: item
      )
    end
  end
end
