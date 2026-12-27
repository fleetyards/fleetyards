# frozen_string_literal: true

require "test_helper"

module GameSync
  class ModelMatcherTest < ActiveSupport::TestCase
    setup do
      @ballista = create(:model, sc_key: "anvl_ballista")
      @idris = create(:model, sc_key: "aegs_idris_p")
    end

    test "matches a class name to the model with that game key, ignoring case" do
      assert_equal @idris, ModelMatcher.new.match("AEGS_Idris_P")
    end

    test "resolves a variant or livery to the ship it extends" do
      assert_equal @ballista, ModelMatcher.new.match("ANVL_Ballista_EA_Outlaw")
    end

    test "follows a livery decision on an unlisted game key to its base ship" do
      create(:sc_data_unlisted_model, identifier: "anvl_heavy_ballista_snowblind", decision: "paint", base_model: @ballista)

      assert_equal @ballista, ModelMatcher.new.match("ANVL_Heavy_Ballista_Snowblind")
    end

    test "follows a model decision on an unlisted game key" do
      other = create(:model, sc_key: "misc_other")
      create(:sc_data_unlisted_model, identifier: "drak_newhull_special", decision: "model", model: other)

      assert_equal other, ModelMatcher.new.match("DRAK_Newhull_Special")
    end

    test "follows a loadout decision on an unlisted game key to the ship it is flown on" do
      create(:sc_data_unlisted_model, identifier: "xnaa_night_ballista", decision: "loadout", model: @ballista, loadout_name: "Night")

      assert_equal @ballista, ModelMatcher.new.match("XNAA_Night_Ballista")
    end

    test "answers nil for a class name no model is known for" do
      assert_nil ModelMatcher.new.match("XNAA_SanTokYai")
      assert_nil ModelMatcher.new.match("")
    end
  end
end
