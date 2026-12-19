# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261219120000_tag_cleaning_ships").to_s

class TagCleaningShipsTest < ActiveSupport::TestCase
  def migrate
    ActiveRecord::Migration.suppress_messages { TagCleaningShips.new.up }
  end

  test "gives the key to a ship the matrix words as cleaning" do
    model = create(:model, rsi_focus: "Cleaning", foci: [])

    migrate

    assert_equal %w[cleaning], model.reload.foci
  end

  test "leaves keys already there and other wordings alone" do
    picked = create(:model, rsi_focus: "Cleaning", foci: %w[salvage])
    other = create(:model, rsi_focus: "Turret", foci: [])

    migrate

    assert_equal %w[salvage], picked.reload.foci
    assert_empty other.reload.foci
  end
end
