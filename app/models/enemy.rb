# frozen_string_literal: true

# A player on somebody's kill-on-sight list. Only the user who keeps the list
# ever sees it, and the player on it need not have an account here.
class Enemy < ApplicationRecord
  MAX_PER_USER = 1000
  MAX_NAME_LENGTH = 60
  MAX_NOTE_LENGTH = 200
  NAME_FORMAT = /\A[A-Za-z0-9_-]+\z/

  belongs_to :user

  normalizes :note, with: ->(note) { note.strip }

  validates :name, presence: true, length: {maximum: MAX_NAME_LENGTH}, format: {with: NAME_FORMAT, allow_blank: true},
    uniqueness: {scope: :user_id, case_sensitive: false}
  validates :note, length: {maximum: MAX_NOTE_LENGTH}
  validates :added_at, presence: true
  validate :enemy_limit, on: :create

  # RSI handles are the same player whatever their case.
  def self.named(name)
    where("lower(enemies.name) = ?", name.to_s.downcase)
  end

  private def enemy_limit
    return unless user && user.enemies.count >= MAX_PER_USER

    errors.add(:base, :enemy_limit_reached, count: MAX_PER_USER)
  end
end
