# frozen_string_literal: true

require "test_helper"

class FleetAwardCatalogueTest < ActiveSupport::TestCase
  setup do
    @fleet = create(:fleet)
  end

  test "every entry has a known symbol and a name in every locale" do
    symbols = FleetAwardCatalogue.entries.map(&:symbol) + FleetAwardCatalogue::TRACKS.map(&:symbol)

    assert_empty symbols - FleetAward::SYMBOLS

    I18n.available_locales.each do |locale|
      I18n.with_locale(locale) do
        FleetAwardCatalogue.entries.each do |entry|
          refute_match(/translation missing/i, FleetAwardCatalogue.name(entry.key), "#{locale} #{entry.key}")
          refute_match(/translation missing/i, FleetAwardCatalogue.description(entry.key), "#{locale} #{entry.key}")
        end

        FleetAwardCatalogue::TRACKS.each do |track|
          refute_match(/translation missing/i, FleetAwardCatalogue.track_name(track.key), "#{locale} #{track.key}")
          track.steps.each do |step|
            refute_match(/translation missing/i, FleetAwardCatalogue.step_name(track.key, step), "#{locale} #{step}")
          end
        end
      end
    end
  end

  test "adopting an award copies it in the current language" do
    I18n.with_locale(:de) { FleetAwardCatalogue.adopt!(@fleet, ["combat_medic"]) }

    award = @fleet.fleet_awards.sole
    assert_equal "Sanitäter", award.name
    assert_equal "qualification", award.kind
    assert_equal "kit-medical", award.symbol
    assert_equal "combat_medic", award.catalogue_key
  end

  test "adopting a track copies every step, lowest first" do
    FleetAwardCatalogue.adopt!(@fleet, ["navy"])

    track = @fleet.fleet_award_tracks.sole
    assert_equal "navy", track.catalogue_key
    assert_equal %w[Cadet Ensign Lieutenant Lieutenant\ Commander Commander Captain], track.fleet_awards.map(&:name)
    assert track.fleet_awards.all? { |award| award.kind == "rank" && award.symbol == "idris" }
  end

  test "two tracks with a step of the same name both adopt" do
    FleetAwardCatalogue.adopt!(@fleet, %w[navy marines])

    assert_equal 2, @fleet.fleet_awards.where(name: "Lieutenant").count
  end

  test "adopting the same keys twice creates nothing new" do
    FleetAwardCatalogue.adopt!(@fleet, %w[ace navy])

    assert_no_difference -> { FleetAward.count } do
      assert_empty FleetAwardCatalogue.adopt!(@fleet, %w[ace navy])
    end
  end

  test "an award the fleet already named itself is adopted under a free name" do
    create(:fleet_award, fleet: @fleet, kind: "commendation", name: "Ace")

    FleetAwardCatalogue.adopt!(@fleet, ["ace"])

    assert_equal "Ace 2", @fleet.fleet_awards.find_by(catalogue_key: "ace").name
  end

  test "an unknown key is refused before anything is created" do
    assert_no_difference -> { FleetAward.count } do
      assert_raises(ArgumentError) { FleetAwardCatalogue.adopt!(@fleet, %w[ace warp_drive]) }
    end
  end
end
