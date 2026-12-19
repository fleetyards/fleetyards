# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/data/20261219130000_tag_fabrication_ships").to_s

class TagFabricationShipsTest < ActiveSupport::TestCase
  def migrate
    ActiveRecord::Migration.suppress_messages { TagFabricationShips.new.up }
  end

  test "gives the key to a ship the game files word as fabrication" do
    model = create(:model, sc_role: "Fabrication", foci: [])

    migrate

    assert_equal %w[fabrication], model.reload.foci
  end

  test "leaves keys already there and other wordings alone" do
    picked = create(:model, sc_role: "Fabrication", foci: %w[salvage])
    other = create(:model, sc_role: "Turret", foci: [])

    migrate

    assert_equal %w[salvage], picked.reload.foci
    assert_empty other.reload.foci
  end
end
