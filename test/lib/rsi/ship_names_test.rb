# frozen_string_literal: true

require "test_helper"

class Rsi::ShipNamesTest < ActiveSupport::TestCase
  test "gives a hull the names of the painted pledges it is sold as" do
    assert_includes Rsi::ShipNames.aliases(["Mustang Alpha"]), "mustang alpha vindicator"
    assert_includes Rsi::ShipNames.aliases(["MOLE"]), "mole - carbon edition"
    assert_includes Rsi::ShipNames.aliases(["Caterpillar"]), "caterpillar 2949 best in show"
  end

  test "keeps a painted pledge's paint out of a hull's names" do
    assert_not_includes Rsi::ShipNames.aliases(["Argo Mole Carbon Edition"]), "mole - carbon edition"
  end
end
