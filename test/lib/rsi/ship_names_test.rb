# frozen_string_literal: true

require "test_helper"

class Rsi::ShipNamesTest < ActiveSupport::TestCase
  test "gives a hull the names of the painted pledges it is sold as" do
    assert_includes Rsi::ShipNames.aliases(["Mustang Alpha"]), "mustang alpha vindicator"
    assert_includes Rsi::ShipNames.aliases(["Ballista"]), "ballista dunestalker"
  end

  test "leaves a painted pledge's name for the hangar sync to find as a paint" do
    assert_not_includes Rsi::ShipNames::MAPPING.keys, "Mustang Alpha Vindicator"
  end
end
