# frozen_string_literal: true

require "test_helper"
require "support/sc_data_fixture_tree"

module ScData
  module Loader
    class MiningLoaderTest < ActiveSupport::TestCase
      include ScDataFixtureTree

      setup do
        DepositSpawn.delete_all
        DepositOre.delete_all
        DepositBuild.delete_all
        Deposit.delete_all
        OreBuild.delete_all
        Ore.delete_all
      end

      def loader
        fixture_loader(::ScData::Loader::MiningLoader)
      end

      test "#all loads an ore and its build, linked to the commodity it yields" do
        commodity = create(:commodity, sc_key: "items_commodities_iron_ore")

        loader.all

        ore = Ore.find_by!(slug: "iron-ore")
        build = ore.builds.sole

        assert_equal "Iron (Ore)", build.name
        assert_equal FIXTURE_ENVIRONMENT, build.environment
        assert_in_delta(-0.4, build.resistance)
        assert_in_delta 50, build.instability
        assert_in_delta 7.874, build.density
        assert_equal commodity, ore.commodity
      end

      test "#all loads how large a rock gets and what cracking it takes" do
        loader.all

        build = Deposit.find_by!(sc_key: "commonshipmineables_iron").builds.sole

        assert_in_delta 0.4733, build.scu_min
        assert_in_delta 59.1567, build.scu_max
        assert_in_delta 272.0913, build.mass_min
        assert_in_delta 66_542.8905, build.mass_max
        assert_in_delta 0.2, build.decay_per_mass
      end

      test "#all leaves the commodity link to the environment readers get by default" do
        live = create(:commodity, sc_key: "items_commodities_iron_ore")
        ore = create(:ore, sc_key: "iron_ore", sc_ref: "05708bae-1cb1-4e63-bb95-ec7f4a3ef430", commodity: live)

        live.update!(sc_key: "items_commodities_renamed")
        ptu = loader
        ptu.stubs(:default_environment?).returns(false)
        ptu.all

        assert_equal live, ore.reload.commodity
      end

      test "#all files a hand ore under its own name" do
        loader.all

        assert Ore.exists?(slug: "hadanite")
      end

      test "#all adds up the slices a rock lists one ore in" do
        loader.all

        build = Deposit.find_by!(sc_key: "commonshipmineables_iron").builds.sole
        share = build.deposit_ores.sole

        assert_equal "ship", build.category
        assert_equal "surface", build.setting
        assert_equal Ore.find_by!(slug: "iron-ore"), share.ore
        assert_in_delta 44, share.min_percentage
        assert_in_delta 100, share.max_percentage
      end

      test "#all links a spawn to its place and keeps the ones the starmap has none for" do
        pyro2 = create(:location, sc_key: "Pyro2")

        loader.all

        surface = Deposit.find_by!(sc_key: "commonshipmineables_iron").builds.sole.spawns
        asteroid = Deposit.find_by!(sc_key: "commonshipmineablesasteroid_iron").builds.sole.spawns

        assert_equal pyro2, surface.find_by!(provider_key: "hpp_pyro2").location
        assert_in_delta 0.3263, surface.find_by!(provider_key: "hpp_pyro2").share

        halo = asteroid.find_by!(provider_key: "hpp_aaronhalo")

        assert_nil halo.location
        assert_equal "Aaron Halo", halo.name
      end

      test "#all reloading a build replaces its ores and spawns" do
        loader.all

        build = Deposit.find_by!(sc_key: "commonshipmineables_iron").builds.sole
        spawns = build.spawns.count
        build.deposit_ores.sole.update!(min_percentage: 1)

        fixture_loader(::ScData::Loader::MiningLoader).all

        assert_equal spawns, build.reload.spawns.count
        assert_in_delta 44, build.deposit_ores.sole.min_percentage
      end
    end
  end
end
