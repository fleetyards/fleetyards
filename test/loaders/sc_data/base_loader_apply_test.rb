# frozen_string_literal: true

require "test_helper"

# The write seam every loader goes through. Its value is telling the three
# outcomes apart -- `update!` reports a row it rewrote and a row it left alone
# identically, which is what made a badly landed build indistinguishable from a
# no-op in the logs.
module ScData
  module Loader
    class BaseLoaderApplyTest < ActiveSupport::TestCase
      setup do
        @loader = ::ScData::Loader::BaseLoader.new
      end

      test ".all reports no loader the environment has nothing for" do
        Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
        loaders = [::ScData::Loader::SystemLoadoutsLoader, ::ScData::Loader::EquipmentLoader]
        ::ScData::Loader::BaseLoader.stubs(:loaders).returns(loaders)
        loaders.each { |loader| loader.any_instance.stubs(:all) }

        reported = %w[live ptu].index_with do |environment|
          ::ScData::Source.with(::ScData::Source.find(environment)) { ::ScData::Loader::BaseLoader.all.keys }
        end

        assert_equal({"live" => %w[SystemLoadoutsLoader EquipmentLoader], "ptu" => %w[EquipmentLoader]}, reported)
      end

      test "#apply saves a new record and counts it as created" do
        commodity = @loader.apply(Commodity.new, {sc_key: "agricium"})

        assert_predicate commodity, :persisted?
        assert_equal "agricium", commodity.sc_key
        assert_equal({created: 1, updated: 0, unchanged: 0}, @loader.stats["Commodity"])
      end

      test "#apply counts a record whose attributes moved as updated" do
        commodity = create(:commodity, sc_ref: "old")

        @loader.apply(commodity, {sc_ref: "new"})

        assert_equal "new", commodity.reload.sc_ref
        assert_equal({created: 0, updated: 1, unchanged: 0}, @loader.stats["Commodity"])
      end

      # The distinction the seam exists for: assigning the values a row already
      # holds is not a write, and a run of those should not read as one.
      test "#apply counts a record assigned its own values as unchanged" do
        commodity = create(:commodity, sc_ref: "same")

        @loader.apply(commodity, {sc_ref: "same"})

        assert_equal({created: 0, updated: 0, unchanged: 1}, @loader.stats["Commodity"])
      end

      test "#apply returns the record so a caller can keep using it" do
        commodity = create(:commodity)

        assert_equal commodity, @loader.apply(commodity, {sc_ref: "whatever"})
      end

      test "#apply raises rather than saving an invalid record" do
        create(:commodity, sc_key: "agricium")

        assert_raises(ActiveRecord::RecordInvalid) { @loader.apply(Commodity.new, {sc_key: "agricium"}) }
      end

      # Counted separately from `apply` because it deliberately skips
      # validations and callbacks, so `changed?` is never consulted.
      # `hidden` rather than `in_game`: what is under test is the counting, and
      # `in_game?` reads a build row now rather than a column, so writing it
      # through `apply_columns` would prove nothing.
      test "#apply_columns writes the columns and counts an update" do
        model = create(:model, hidden: false)

        @loader.apply_columns(model, {hidden: true})

        assert_predicate model.reload, :hidden?
        assert_equal({created: 0, updated: 1, unchanged: 0}, @loader.stats["Model"])
      end

      test "counts are kept per model class" do
        @loader.apply(Commodity.new, {sc_key: "agricium"})
        @loader.apply(Commodity.new, {sc_key: "aluminium"})
        @loader.apply_columns(create(:model), {hidden: true})

        assert_equal 2, @loader.stats["Commodity"][:created]
        assert_equal 1, @loader.stats["Model"][:updated]
      end

      test "#stats_summary says so plainly when a run wrote nothing" do
        assert_equal "nothing written", @loader.stats_summary
      end

      test "#stats_summary names each class and its counts" do
        @loader.apply(Commodity.new, {sc_key: "agricium"})

        assert_equal "Commodity created=1 updated=0 unchanged=0", @loader.stats_summary
      end
    end
  end
end
