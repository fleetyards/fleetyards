# frozen_string_literal: true

require "test_helper"

class EnemyTest < ActiveSupport::TestCase
  test "only takes what can be a player name" do
    ["", "two words", "a/b", "Pilöt", "name\n", "a" * 61].each do |name|
      assert_not build(:enemy, name:).valid?, name.inspect
    end
    assert build(:enemy, name: "Some_Pilot-1").valid?
  end

  test "lists a player once per user, whatever the case" do
    enemy = create(:enemy, name: "Some_Pilot")

    assert_not build(:enemy, user: enemy.user, name: "some_pilot").valid?
    assert build(:enemy, name: "some_pilot").valid?
  end

  test "stops at the limit" do
    user = create(:user)
    Enemy.insert_all!(Array.new(Enemy::MAX_PER_USER) { |n| {user_id: user.id, name: "Pirate#{n}", added_at: Time.current} })

    assert build(:enemy, user:).tap(&:validate).errors.added?(:base, :enemy_limit_reached, count: Enemy::MAX_PER_USER)
    assert_predicate user.enemies.first.tap { it.note = "changed" }, :valid?
  end

  test "goes with the user" do
    enemy = create(:enemy)
    enemy.user.destroy!

    assert_not Enemy.exists?(enemy.id)
  end
end
