# frozen_string_literal: true

# A named filter for one list, kept as the list's URL query so applying it is
# just opening the list with that query.
class SavedFilter < ApplicationRecord
  MAX_PER_USER = 50
  MAX_NAME_LENGTH = 100
  MAX_PATH_LENGTH = 255
  MAX_QUERY_LENGTH = 4000

  belongs_to :user

  before_validation :normalize_path
  before_validation :normalize_query

  validates :name, presence: true, length: {maximum: MAX_NAME_LENGTH}, uniqueness: {scope: %i[user_id path]}
  validates :path, presence: true, length: {maximum: MAX_PATH_LENGTH}, format: {with: %r{\A/[^?#\s]*\z}}
  validates :query, length: {maximum: MAX_QUERY_LENGTH}
  validate :filter_limit, on: :create

  # The list remembers its last filter under the same path, and one written with
  # a trailing slash would never be found again.
  def self.normalize_path(path)
    path.to_s.strip.sub(%r{(?<=.)/+\z}, "")
  end

  private def normalize_path
    self.path = self.class.normalize_path(path) unless path.nil?
  end

  private def normalize_query
    self.query = query.to_s.strip.delete_prefix("?")
  end

  private def filter_limit
    return unless user && user.saved_filters.count >= MAX_PER_USER

    errors.add(:base, :saved_filter_limit_reached, count: MAX_PER_USER)
  end
end
