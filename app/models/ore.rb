# frozen_string_literal: true

# Something players mine, named after the commodity it is sold as.
class Ore < ApplicationRecord
  include ScDataVersioned

  # Hand and vehicle ores are filed under their tool: `minableelement_fps_aphorite`
  # is `aphorite`.
  KEY_PREFIX = /\Aminableelement_(?<tool>fps|groundvehicle)_/

  # Hand and vehicle mining can each have an ore of the same name -- the files
  # carry a carinite for both -- and the second to arrive keeps its tool.
  TOOL_SLUGS = {"fps" => "hand", "groundvehicle" => "vehicle"}.freeze

  belongs_to :commodity, optional: true, inverse_of: :ores

  has_many :builds, class_name: "OreBuild", dependent: :destroy

  has_one :build, -> { current(::Ore.served_source) },
    class_name: "OreBuild", inverse_of: :ore

  has_one :last_build,
    -> { for_source.order(created_at: :desc) },
    class_name: "OreBuild", inverse_of: :ore

  has_many :deposit_ores, dependent: :destroy

  scope :current_version, ->(flag = true, source = ::ScData::Source.current) {
    if ActiveModel::Type::Boolean.new.cast(flag)
      where(id: OreBuild.current(served_source(source)).select(:ore_id))
    else
      all
    end
  }

  # Ores a rock mined with that tool carries, in the build being read.
  scope :mined_with, ->(category, source = ::Deposit.served_source) {
    where(id: ::DepositOre.current(source).merge(::DepositBuild.where(category:)).select(:ore_id))
  }

  before_validation :assign_slug

  validates :sc_ref, presence: true, uniqueness: true
  validates :sc_key, presence: true, uniqueness: true
  validates :slug, presence: true, uniqueness: true

  def self.current_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      INNER JOIN ore_builds AS ore_facts
        ON ore_facts.ore_id = ores.id
       AND ore_facts.environment = ?
       AND ore_facts.version = ?
    SQL
  end

  def self.all_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      LEFT JOIN (
        SELECT DISTINCT ON (ore_id) *
        FROM ore_builds
        WHERE environment = ?
        ORDER BY ore_id, (version = ?) DESC, created_at DESC
      ) AS ore_facts ON ore_facts.ore_id = ores.id
    SQL
  end

  # Derived from the key alone, so an ore keeps its URL through a rename.
  def self.slug_for_key(key)
    key.to_s.sub(KEY_PREFIX, "").tr("_", "-").presence
  end

  # The tools each ore is mined with in the build being read, keyed by ore id.
  def self.categories(ids, source = ::Deposit.served_source)
    ::DepositOre.current(source)
      .where(ore_id: ids)
      .distinct
      .pluck(:ore_id, "deposit_builds.category")
      .each_with_object(Hash.new { |hash, key| hash[key] = [] }) { |(id, category), index| index[id] << category }
      .transform_values { |categories| categories.sort_by { |category| ::DepositBuild::CATEGORIES.index(category) } }
  end

  def facts
    build || last_build
  end

  (OreBuild::FACTS - [:name]).each do |fact|
    define_method(fact) { facts&.public_send(fact) }
  end

  def name
    facts&.name || super
  end

  # The rocks that carry this ore in the build being read, richest first.
  def current_deposit_ores(source = ::Deposit.served_source)
    deposit_ores.current(source)
      .includes(deposit_build: [:deposit, {spawns: {location: [:build, :last_build, :parent]}}])
      .order(max_percentage: :desc)
  end

  # Kept once set, so a page keeps its URL when a namesake arrives later.
  private def assign_slug
    return if slug.present? && !sc_key_changed?

    base = self.class.slug_for_key(sc_key)
    tool = TOOL_SLUGS[sc_key.to_s[KEY_PREFIX, :tool]]

    self.slug = if tool && self.class.where(slug: base).where.not(id:).exists?
      "#{base}-#{tool}"
    else
      base
    end
  end
end
