# frozen_string_literal: true

# A kind of rock: the mix of ores it holds and where it spawns. Its pages are
# the ores it carries, so it has no slug of its own.
class Deposit < ApplicationRecord
  include ScDataVersioned

  has_many :builds, class_name: "DepositBuild", dependent: :destroy

  has_one :build, -> { current(::Deposit.served_source) },
    class_name: "DepositBuild", inverse_of: :deposit

  has_one :last_build,
    -> { for_source.order(created_at: :desc) },
    class_name: "DepositBuild", inverse_of: :deposit

  scope :current_version, ->(flag = true, source = ::ScData::Source.current) {
    if ActiveModel::Type::Boolean.new.cast(flag)
      where(id: DepositBuild.current(served_source(source)).select(:deposit_id))
    else
      all
    end
  }

  validates :sc_ref, presence: true, uniqueness: true
  validates :sc_key, presence: true, uniqueness: true

  def self.current_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      INNER JOIN deposit_builds AS deposit_facts
        ON deposit_facts.deposit_id = deposits.id
       AND deposit_facts.environment = ?
       AND deposit_facts.version = ?
    SQL
  end

  def self.all_facts_join(source)
    sanitize_sql_array([<<~SQL.squish, source.environment, source.version])
      LEFT JOIN (
        SELECT DISTINCT ON (deposit_id) *
        FROM deposit_builds
        WHERE environment = ?
        ORDER BY deposit_id, (version = ?) DESC, created_at DESC
      ) AS deposit_facts ON deposit_facts.deposit_id = deposits.id
    SQL
  end

  def facts
    build || last_build
  end

  (DepositBuild::FACTS - [:name]).each do |fact|
    define_method(fact) { facts&.public_send(fact) }
  end

  def name
    facts&.name || super
  end
end
