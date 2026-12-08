# frozen_string_literal: true

require "test_helper"
require "support/sc_data_contract_tree"

module ScData
  module Contract
    class MiningContractTest < ActiveSupport::TestCase
      include ScDataContractTree

      setup do
        require_real_tree

        DepositSpawn.delete_all
        DepositOre.delete_all
        DepositBuild.delete_all
        Deposit.delete_all
        OreBuild.delete_all
        Ore.delete_all
      end

      test "the export still carries ores for every tool, and rocks whose shares add up" do
        real_tree_loader(::ScData::Loader::MiningLoader).all

        assert_operator Ore.count, :>=, 26
        assert_equal DepositBuild::CATEGORIES.sort, DepositBuild.distinct.pluck(:category).sort

        assert_empty OreBuild.where(name: nil).pluck(:ore_id), "an ore without a name has no page to show"

        # The ore shares of a rock are written so their maximums make a whole
        # rock. Summing an ore's slices relies on that.
        maximums = DepositOre.group(:deposit_build_id).sum(:max_percentage)

        assert_empty maximums.reject { |_build, total| (total - 100).abs < 0.01 }
      end

      test "every rock is sized, and a larger rock is never lighter" do
        real_tree_loader(::ScData::Loader::MiningLoader).all

        assert_empty DepositBuild.where(scu_max: nil).or(DepositBuild.where(mass_max: nil)).pluck(:name),
          "a rock the export has no shape for gets no yield or mass"
        assert_empty DepositBuild.where("scu_min > scu_max OR mass_min > mass_max").pluck(:name)
        assert_empty DepositBuild.where(decay_per_mass: nil).pluck(:name)
      end
    end
  end
end
