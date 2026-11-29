# frozen_string_literal: true

require "test_helper"

class UserTest < ActiveSupport::TestCase
  class DestroyTest < UserTest
    setup do
      @user = create(:user)
    end

    test "destroys a user without fleet memberships" do
      assert @user.destroy
      refute User.exists?(@user.id)
    end

    test "destroys a user who is the sole member of a fleet with a permanent role" do
      fleet = create(:fleet, admins: [@user])

      assert @user.destroy
      refute User.exists?(@user.id)
      refute Fleet.exists?(fleet.id)
    end

    test "prevents destruction when user has a permanent role in a multi-member fleet" do
      other_user = create(:user)
      fleet = create(:fleet, admins: [@user], members: [other_user])

      assert_equal false, @user.destroy
      assert_includes @user.errors[:base], I18n.t("activerecord.errors.models.user.attributes.base.has_permanent_fleet_memberships", fleets: fleet.name)
      assert User.exists?(@user.id)
    end

    test "destroys a user with a non-permanent fleet role in a multi-member fleet" do
      other_user = create(:user)
      create(:fleet, admins: [other_user], members: [@user])

      assert @user.destroy
      refute User.exists?(@user.id)
    end

    test "destroys the user and multi-member fleet when destroy_fleets is set" do
      other_user = create(:user)
      fleet = create(:fleet, admins: [@user], members: [other_user])

      @user.destroy_fleets = true

      assert @user.destroy
      refute User.exists?(@user.id)
      refute Fleet.exists?(fleet.id)
    end

    test "returns a symbolic error code for has_permanent_fleet_memberships" do
      other_user = create(:user)
      create(:fleet, admins: [@user], members: [other_user])

      assert_equal false, @user.destroy
      error = @user.errors.where(:base).first
      assert_equal :has_permanent_fleet_memberships, error.type
    end

    test "destroys a user who shares admin role with another admin" do
      co_admin = create(:user)
      fleet = create(:fleet, admins: [@user, co_admin])

      assert @user.destroy
      refute User.exists?(@user.id)
      assert Fleet.exists?(fleet.id)
      assert fleet.fleet_memberships.where(user: co_admin).exists?
    end

    test "destroys a co-admin who leads a squadron" do
      co_admin = create(:user)
      fleet = create(:fleet, admins: [@user, co_admin])
      membership = fleet.fleet_memberships.find_by!(user: @user)
      squadron = create(:fleet_squadron, fleet:)
      create(:fleet_squadron_membership, fleet_squadron: squadron, fleet_membership: membership)

      assert @user.destroy
      refute User.exists?(@user.id)
      refute FleetSquadronMembership.exists?(fleet_membership_id: membership.id)
    end

    test "records the co-admin's departure in the membership history" do
      co_admin = create(:user)
      fleet = create(:fleet, admins: [@user, co_admin])
      membership = fleet.fleet_memberships.find_by!(user: @user)

      assert @user.destroy

      assert PaperTrail::Version.exists?(item_type: "FleetMembership", item_id: membership.id, event: "destroy")
    end

    test "destroys a sole admin whose fleet has squadron members" do
      fleet = create(:fleet, admins: [@user])
      membership = fleet.fleet_memberships.find_by!(user: @user)
      squadron = create(:fleet_squadron, fleet:)
      create(:fleet_squadron_membership, fleet_squadron: squadron, fleet_membership: membership)

      assert @user.destroy
      refute Fleet.exists?(fleet.id)
    end

    test "destroys a co-admin signed up for an event" do
      co_admin = create(:user)
      fleet = create(:fleet, admins: [@user, co_admin])
      membership = fleet.fleet_memberships.find_by!(user: @user)
      slot = create(:fleet_event_slot, slottable: create(:fleet_event_team, fleet_event: create(:fleet_event, fleet:)))
      create(:fleet_event_signup, fleet_event_slot: slot, fleet_membership: membership)

      assert @user.destroy
      refute FleetEventSignup.exists?(fleet_membership_id: membership.id)
    end

    test "destroys a member signed up for an event" do
      admin = create(:user)
      fleet = create(:fleet, admins: [admin], members: [@user])
      membership = fleet.fleet_memberships.find_by!(user: @user)
      slot = create(:fleet_event_slot, slottable: create(:fleet_event_team, fleet_event: create(:fleet_event, fleet:)))
      create(:fleet_event_signup, fleet_event_slot: slot, fleet_membership: membership)

      assert @user.destroy
      refute FleetEventSignup.exists?(fleet_membership_id: membership.id)
    end

    test "tells nobody about each ship when the whole account goes" do
      create_list(:vehicle, 3, user: @user)
      create(:vehicle, user: @user, wanted: true)
      ActionCable.server.expects(:broadcast).never

      assert_no_difference -> { Updater::FleetVehicleUpdateJob.jobs.size } do
        assert @user.destroy
      end
      refute Vehicle.exists?(user_id: @user.id)
    end

    # Two ships of a model with a loaner leave one of the two loaners hidden, and
    # destroying the parent of the shown one would reveal the other.
    test "deletes an account's loaners without revealing any of them first" do
      loaner_model = create(:model)
      parent_model = create(:model).tap { |model| model.loaners << loaner_model }
      create_list(:vehicle, 2, user: @user, model: parent_model)
      assert_equal({false => 1, true => 1}, Vehicle.where(user: @user, loaner: true).pluck(:hidden).tally)

      updates = 0
      count_updates = ->(*, payload) { updates += 1 if payload[:name] == "Vehicle Update" }
      ActiveSupport::Notifications.subscribed(count_updates, "sql.active_record") do
        assert @user.destroy
      end

      assert_equal 0, updates
      refute Vehicle.exists?(user_id: @user.id)
    end

    test "blocks only on fleets where the user is the sole admin" do
      co_admin = create(:user)
      other_member = create(:user)
      shared_admin_fleet = create(:fleet, name: "SharedAdmins", admins: [@user, co_admin])
      sole_admin_fleet = create(:fleet, name: "SoleAdmin", admins: [@user], members: [other_member])

      assert_equal false, @user.destroy
      error = @user.errors.where(:base).first
      assert_equal :has_permanent_fleet_memberships, error.type
      assert_equal "SoleAdmin", error.options[:fleets]
      assert Fleet.exists?(shared_admin_fleet.id)
      assert Fleet.exists?(sole_admin_fleet.id)
    end
  end

  class EmailTest < UserTest
    test "refuses a mailbox name outside ASCII" do
      user = build(:user, email: "pilot.lo\u00f9mbardo@example.com")

      refute user.valid?
      assert user.errors.of_kind?(:email, :invalid)
    end

    test "accepts a plain address" do
      assert build(:user, email: "pilot+fleet@example.com").valid?
    end

    test "leaves an existing address alone when it is not changed" do
      user = create(:user)
      user.update_column(:email, "pilot.lo\u00f9mbardo@example.com")

      assert user.reload.valid?
    end
  end

  class SupporterTest < UserTest
    setup do
      @user = create(:user)
    end

    test "a live contribution makes the user a supporter" do
      create(:supporter_contribution, user: @user, started_at: Date.current)

      assert @user.supporter?
    end

    test "a maintainer is an ongoing supporter at the highest tier" do
      @user.update!(maintainer: true)

      assert @user.supporter?
      assert_equal User::SUPPORTER_TIERS.keys.max, @user.supporter_tier
      assert @user.supporter_recurring?
      assert_nil @user.supporter_until
    end

    test "a maintainer keeps the highest tier above a smaller contribution" do
      create(:supporter_contribution, user: @user, amount_cents: 100, started_at: Date.current)
      @user.update!(maintainer: true)

      assert_equal User::SUPPORTER_TIERS.keys.max, @user.reload.supporter_tier
    end

    test "losing the maintainer flag leaves only what was contributed" do
      @user.update!(maintainer: true)
      @user.update!(maintainer: false)

      assert_not @user.reload.supporter?
      assert_equal 0, @user.supporter_tier
    end

    # Anonymity decides whether the contribution is named on the supporters
    # page, and nothing else. Both halves are asserted here because the rule is
    # only meaningful as a pair.
    test "an anonymous contribution earns the badge and stays unnamed" do
      contribution = create(:supporter_contribution, :anonymous, user: @user, started_at: Date.current)

      assert @user.supporter?
      assert_nil contribution.public_name
    end

    test "a named contribution earns the badge and is named" do
      contribution = create(:supporter_contribution, user: @user, name: "Jo", started_at: Date.current)

      assert @user.supporter?
      assert_equal @user.username, contribution.public_name
    end

    test "a contribution that ended before this month earns nothing" do
      create(:supporter_contribution, :recurring, user: @user,
        started_at: 1.year.ago.to_date, ended_at: 2.months.ago.to_date)

      refute @user.supporter?
    end

    # A donation can land before its donor has an account. The linker only ever
    # matches a confirmed address, so confirmation is the moment it resolves.
    test "confirming an account claims a contribution that arrived first" do
      contribution = create(:supporter_contribution, payer_email: "later@example.test")
      user = create(:user, email: "later@example.test", confirmed_at: nil)

      assert_nil contribution.reload.user

      user.update!(confirmed_at: Time.current)

      assert_equal user, contribution.reload.user
    end

    test "confirming claims a contribution paid from the other Gmail domain" do
      contribution = create(:supporter_contribution, payer_email: "later@googlemail.com")
      user = create(:user, email: "later@gmail.com", confirmed_at: nil)

      user.update!(confirmed_at: Time.current)

      assert_equal user, contribution.reload.user
    end

    test "confirming claims nothing that is already linked or addressed elsewhere" do
      mine = create(:user, confirmed_at: Time.current)
      taken = create(:supporter_contribution, payer_email: "later@example.test", user: mine)
      other = create(:supporter_contribution, payer_email: "somebody@example.test")

      create(:user, email: "later@example.test", confirmed_at: nil).update!(confirmed_at: Time.current)

      assert_equal mine, taken.reload.user
      assert_nil other.reload.user
    end

    # Devise's reconfirmation changes confirmed_at as well as email, so this is
    # the path the confirmation arm already covered. Asserted because it is the
    # one a reviewer expected to be broken.
    test "reconfirming to a new address claims a contribution for it" do
      contribution = create(:supporter_contribution, payer_email: "moved@example.test")
      user = create(:user, confirmed_at: Time.current)

      user.update!(email: "moved@example.test")
      user.confirm

      assert_equal user, contribution.reload.user
    end

    # The case confirmed_at alone would miss: an admin moving an account.
    test "an admin moving an address without reconfirmation still claims it" do
      contribution = create(:supporter_contribution, payer_email: "forced@example.test")
      user = create(:user, confirmed_at: Time.current)

      user.skip_reconfirmation!
      user.update!(email: "forced@example.test")

      assert_equal user, contribution.reload.user
    end

    # Platforms are not careful with whitespace, and an address with a stray
    # space matches nothing without a word of warning.
    test "a payer email with surrounding space is still claimed" do
      contribution = create(:supporter_contribution, payer_email: "  Spaced@Example.test  ")

      assert_equal "spaced@example.test", contribution.reload.payer_email

      user = create(:user, email: "spaced@example.test", confirmed_at: Time.current)

      assert_equal user, contribution.reload.user
    end

    # The three supporter answers share one loaded set, and `reload` clears the
    # association cache but not a plain ivar -- so the clearing is explicit.
    test "reloading re-reads the contributions the answers are drawn from" do
      refute @user.supporter?

      create(:supporter_contribution, user: @user, started_at: Date.current)

      refute @user.supporter?
      assert @user.reload.supporter?
    end

    # The admin user list renders supporter status per row, so the preloaded
    # path has to answer from memory -- otherwise a page of thirty users pays
    # for thirty round trips that the preload was supposed to replace.
    test "a preloaded association answers without asking the database again" do
      create(:supporter_contribution, user: @user, amount_cents: 600, started_at: Date.current)

      user = User.includes(:supporter_contributions).find(@user.id)

      queries = 0
      subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
        queries += 1 unless /SCHEMA|TRANSACTION/.match?(payload[:name].to_s)
      end

      begin
        assert user.supporter?
        assert_equal 2, user.supporter_tier
        assert_equal Date.current + 1.month - 1.day, user.supporter_until
        user.fleet_tier_until
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end

      assert_equal 0, queries
    end

    # Ten euros at five a month is two months, counted from the day it was given.
    test "a donation buys whole months from the day it was given" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.new(2026, 9, 15))

      travel_to Date.new(2026, 9, 17) do
        assert_equal Date.new(2026, 11, 15), @user.reload.fleet_tier_until
      end
    end

    # Whole months only: seven fifty buys one, not one and a half. The tier is
    # held or it is not, so there are no part months and no day arithmetic.
    test "a part month is not bought" do
      create(:supporter_contribution, user: @user,
        amount_cents: 750, started_at: Date.new(2026, 9, 15))

      travel_to Date.new(2026, 9, 17) do
        assert_equal Date.new(2026, 10, 15), @user.reload.fleet_tier_until
      end
    end

    test "an amount under the monthly rate buys nothing" do
      create(:supporter_contribution, user: @user,
        amount_cents: 400, started_at: Date.new(2026, 9, 15))

      travel_to Date.new(2026, 9, 17) do
        assert_nil @user.reload.fleet_tier_until
      end
    end

    # The date is fixed when the money arrives, so it does not vanish at the
    # month rollover the way supporter status does.
    test "a donation from a past month still runs" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.new(2026, 8, 15))

      travel_to Date.new(2026, 9, 17) do
        assert_equal Date.new(2026, 10, 15), @user.reload.fleet_tier_until
      end
    end

    # A donation arriving while the last one is still running adds to it rather
    # than overlapping it.
    test "donations stack onto what is already paid for" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.new(2026, 8, 15))
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.new(2026, 9, 1))

      travel_to Date.new(2026, 9, 17) do
        # August's two months run to 15 October; September's start there.
        assert_equal Date.new(2026, 12, 15), @user.reload.fleet_tier_until
      end
    end

    # It keeps paying, so there is no day to name -- and naming one meant a
    # standing pledge a year old reporting a date eleven months past.
    test "a standing pledge has no run-out date" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 500, started_at: 1.year.ago.to_date, ended_at: nil)

      assert @user.reload.fleet_tier_ongoing?
      assert_nil @user.fleet_tier_until
    end

    # A Patreon pledge is written recurring and open-ended while it stands, so
    # this is the case the admin sees for every active patron.
    test "an active patron holds the fleet tier while paying" do
      create(:supporter_contribution, :patreon, user: @user,
        amount_cents: 500, started_at: Date.new(2026, 1, 10), ended_at: nil)

      assert @user.reload.fleet_tier_ongoing?
    end

    test "a maintainer holds the fleet tier with no run-out date" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: 1.year.ago.to_date)
      @user.update!(maintainer: true)

      assert @user.reload.fleet_tier_ongoing?
      assert_nil @user.fleet_tier_until
    end

    # Two euros a month does not buy a five euro month, so it funds nothing --
    # the same answer a four euro donation gets.
    test "a standing pledge under the rate funds nothing" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 200, started_at: 1.year.ago.to_date, ended_at: nil)

      refute @user.reload.fleet_tier_ongoing?
      assert_nil @user.fleet_tier_until
    end

    # The pledge is worth nothing, but it must not swallow what was bought
    # outright alongside it.
    test "a sub-rate pledge leaves a donation's months alone" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 200, started_at: Date.new(2026, 1, 10), ended_at: nil)
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.new(2026, 9, 15))

      travel_to Date.new(2026, 9, 17) do
        refute @user.reload.fleet_tier_ongoing?
        assert_equal Date.new(2026, 11, 15), @user.fleet_tier_until
      end
    end

    test "nothing standing is not ongoing" do
      refute @user.fleet_tier_ongoing?
    end

    # A pledge funds the month it is billed for and banks nothing, so it runs to
    # the day it stopped.
    test "an ended pledge runs to the day it stopped" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 500,
        started_at: Date.new(2026, 1, 10), ended_at: Date.new(2026, 8, 10))

      travel_to Date.new(2026, 9, 17) do
        assert_equal Date.new(2026, 8, 10), @user.reload.fleet_tier_until
      end
    end

    # The importer overwrites one row with the latest amount, so counting a
    # month per month it ran would read a patron who raised five euros to ten as
    # having paid ten all along.
    test "a raised pledge does not backdate its new amount" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 1000,
        started_at: Date.new(2026, 1, 10), ended_at: Date.new(2026, 8, 10))

      travel_to Date.new(2026, 9, 17) do
        assert_equal Date.new(2026, 8, 10), @user.reload.fleet_tier_until
      end
    end

    # `started_at` is free to be ahead of today, and a pledge that has not begun
    # funds nothing yet.
    test "a pledge dated in the future is not yet standing" do
      create(:supporter_contribution, :recurring, user: @user,
        amount_cents: 500, started_at: Date.current + 1.month, ended_at: nil)

      refute @user.reload.fleet_tier_ongoing?
      assert_nil @user.fleet_tier_until
    end

    test "a donation dated in the future buys nothing yet" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.current + 1.month)

      assert_nil @user.reload.fleet_tier_until
    end

    # The band a month's spend falls in, and how long that money lasts, are two
    # questions. Nothing here moves the tier.
    test "the fleet tier does not disturb the supporter tier" do
      create(:supporter_contribution, user: @user,
        amount_cents: 1000, started_at: Date.current)

      assert_equal 2, @user.reload.supporter_tier
      assert_equal Date.current + 1.month - 1.day, @user.supporter_until
    end

    test "no contributions means no fleet tier" do
      assert_nil @user.fleet_tier_until
    end

    test "nothing active has no expiry to name" do
      assert_nil @user.supporter_until
    end

    test "a one-off lapses a month after the day it arrived" do
      create(:supporter_contribution, user: @user, started_at: Date.current)

      assert_equal Date.current + 1.month - 1.day, @user.reload.supporter_until
    end

    # The month boundary is not where support ends: a donation from the 16th
    # still counts on the 1st.
    test "a one-off from last month still counts after the month turns" do
      travel_to Date.new(2026, 11, 1) do
        create(:supporter_contribution, user: @user, amount_cents: 600, started_at: Date.new(2026, 10, 16))

        assert @user.reload.supporter?
        assert_equal 2, @user.supporter_tier
        assert_equal Date.new(2026, 11, 15), @user.supporter_until
      end
    end

    test "a one-off stops counting a month after the day it arrived" do
      travel_to Date.new(2026, 11, 16) do
        create(:supporter_contribution, user: @user, started_at: Date.new(2026, 10, 16))

        refute @user.reload.supporter?
      end
    end

    test "an open-ended recurring pledge has no expiry to name" do
      create(:supporter_contribution, :recurring, user: @user,
        started_at: 1.year.ago.to_date, ended_at: nil)

      assert @user.reload.supporter?
      assert_nil @user.supporter_until
    end

    # The month is the unit, so an end date part-way through one still covers the
    # rest of it.
    test "an ended recurring pledge lapses at the end of its final month" do
      ends_on = Date.current.next_month.beginning_of_month + 4

      create(:supporter_contribution, :recurring, user: @user,
        started_at: 1.year.ago.to_date, ended_at: ends_on)

      assert_equal ends_on.end_of_month, @user.reload.supporter_until
    end

    # Support ends when the last contribution does, not when the first one runs
    # out -- an extra one-off must never shorten a pledge that outlives it.
    test "the latest active contribution sets the expiry" do
      later = Date.current.next_month.end_of_month

      create(:supporter_contribution, user: @user, started_at: Date.current)
      create(:supporter_contribution, :recurring, user: @user,
        started_at: 1.year.ago.to_date, ended_at: later)

      assert_equal later, @user.reload.supporter_until
    end

    test "no contributions is tier zero" do
      assert_equal 0, @user.supporter_tier
    end

    test "the tier follows this month's total" do
      create(:supporter_contribution, user: @user, amount_cents: 100, started_at: Date.current)

      assert_equal 1, @user.reload.supporter_tier

      create(:supporter_contribution, user: @user, amount_cents: 500, started_at: Date.current)

      assert_equal 2, @user.reload.supporter_tier

      create(:supporter_contribution, user: @user, amount_cents: 2000, started_at: Date.current)

      assert_equal 3, @user.reload.supporter_tier
    end

    # Whole euros, so the gap between two bands belongs to the lower one.
    test "an amount between two bands stays in the lower one" do
      create(:supporter_contribution, user: @user, amount_cents: 550, started_at: Date.current)

      assert_equal 1, @user.reload.supporter_tier
    end

    test "a contribution below the first threshold earns a badge but no tier" do
      create(:supporter_contribution, user: @user, amount_cents: 50, started_at: Date.current)

      assert @user.supporter?
      assert_equal 0, @user.reload.supporter_tier
    end

    # The band is what was given this month and nothing else: a standing pledge
    # is marked beside the insignia rather than promoted past somebody who gave
    # more in one go.
    test "a recurring pledge does not move the band" do
      create(:supporter_contribution, :patreon, user: @user, amount_cents: 120,
        started_at: 1.year.ago.to_date, ended_at: nil)

      assert_equal 1, @user.reload.supporter_tier
      assert @user.supporter_recurring?
    end

    test "a one-off is not recurring whatever it was paid on" do
      create(:supporter_contribution, :patreon, user: @user, amount_cents: 120,
        recurring: false, started_at: Date.current)

      assert_equal 1, @user.reload.supporter_tier
      refute @user.supporter_recurring?
    end

    # The old rule only ever looked at Patreon; a standing pledge is one
    # whatever it was set up on.
    test "recurring is read off any source" do
      create(:supporter_contribution, :kofi, user: @user, amount_cents: 700,
        recurring: true, started_at: 1.year.ago.to_date, ended_at: nil)

      assert_equal 2, @user.reload.supporter_tier
      assert @user.supporter_recurring?
    end

    test "nothing active is not recurring" do
      refute @user.supporter_recurring?
    end

    test "last month's contributions do not count toward the tier" do
      create(:supporter_contribution, user: @user, amount_cents: 900,
        started_at: 2.months.ago.to_date)

      assert_equal 0, @user.reload.supporter_tier
    end

    test "an unlinked contribution belongs to nobody" do
      create(:supporter_contribution, started_at: Date.current)

      refute @user.supporter?
    end

    test "destroying the account keeps the contribution and drops the link" do
      contribution = create(:supporter_contribution, user: @user)

      assert @user.destroy

      assert SupporterContribution.exists?(contribution.id)
      assert_nil contribution.reload.user_id
    end
  end

  # Written with the rows going in through insert_all, which skips the
  # validations and the timestamp defaults a create! would have handled.
  class DefaultNotificationPreferencesTest < UserTest
    test "a new user gets one preference per notification type" do
      user = create(:user)

      assert_equal Notification.notification_types.keys.sort,
        user.notification_preferences.pluck(:notification_type).sort
    end

    test "each preference carries the defaults its type declares" do
      user = create(:user, sale_notify: false)

      expected = Notification.notification_types.each_key.to_h do |type|
        [type, NotificationPreference.defaults_for(type).values_at(:app, :mail, :push)]
      end

      actual = user.notification_preferences.to_h do |preference|
        [preference.notification_type, [preference.app, preference.mail, preference.push]]
      end

      assert_equal expected, actual
    end

    # The signup opt-in seeds this one; the preference decides delivery after.
    test "sale_notify turns the on-sale preference on for both channels" do
      preference = create(:user, sale_notify: true)
        .notification_preferences
        .find_by(notification_type: "model_on_sale")

      assert preference.app
      assert preference.mail
      assert_not preference.push
    end

    test "the rows are timestamped" do
      preference = create(:user).notification_preferences.first

      assert_not_nil preference.created_at
      assert_not_nil preference.updated_at
    end
  end

  class UrlValidationTest < UserTest
    setup do
      @user = create(:user)
    end

    %w[homepage discord twitch youtube].each do |field|
      test "strips protocol from #{field} url" do
        @user.update(field => "https://foo.bar")
        @user.reload
        assert_equal "foo.bar", @user.send(field)
      end

      test "strips double slashes from #{field} url" do
        @user.update(field => "//foo.bar")
        @user.reload
        assert_equal "foo.bar", @user.send(field)
      end

      test "strips http from #{field} url" do
        @user.update(field => "http://foo.bar")
        @user.reload
        assert_equal "foo.bar", @user.send(field)
      end
    end
  end
end

# `counter_cache: true` belongs on a `belongs_to`, and `Vehicle belongs_to :user`
# never declared it -- so on these two scoped `has_many`s it maintained nothing,
# while still making the reflection claim a cached counter with no column behind
# it. `size` then raised `NoMethodError` inside `counter_cache_column`, where
# `count` and `length` answered correctly.
class UserVehicleCountingTest < ActiveSupport::TestCase
  setup do
    @user = create(:user)
    create_list(:vehicle, 3, user: @user, wanted: false)
    create(:vehicle, user: @user, wanted: true)
  end

  test "counts the hangar and the wishlist every way of asking" do
    user = User.find(@user.id)

    assert_equal 3, user.purchased_vehicles.size
    assert_equal 3, user.purchased_vehicles.count
    assert_equal 3, user.purchased_vehicles.length

    assert_equal 1, user.wanted_vehicles.size
    assert_equal 1, user.wanted_vehicles.count
    assert_equal 1, user.wanted_vehicles.length
  end

  test "claims no cached counter for either association" do
    %i[purchased_vehicles wanted_vehicles].each do |association|
      assert_not User.reflect_on_association(association).has_cached_counter?,
        "#{association} claims a cached counter, which has no column behind it"
    end
  end
end

# The two counter columns are still in the schema but retired: ignored a release
# ahead of the migration that drops them, so the release the pre-deploy hook
# migrates out from under has already stopped selecting them.
class UserRetiredCounterColumnsTest < ActiveSupport::TestCase
  RETIRED_COLUMNS = %w[purchased_vehicles_count wanted_vehicles_count]

  test "does not select the retired columns" do
    RETIRED_COLUMNS.each do |column|
      assert_not_includes User.column_names, column
    end

    assert_not_includes User.all.to_sql, "purchased_vehicles_count"
  end

  test "still writes a row the columns are not null on" do
    user = create(:user)

    row = ActiveRecord::Base.connection.select_one(
      "SELECT purchased_vehicles_count, wanted_vehicles_count FROM users WHERE id = '#{user.id}'"
    )

    assert_equal 0, row["purchased_vehicles_count"]
    assert_equal 0, row["wanted_vehicles_count"]
  end

  test "does not offer a retired column as a filter" do
    RETIRED_COLUMNS.each do |column|
      assert_not_includes User.ransackable_attributes, column
    end
  end
  test "#ensure_claim_key! generates once and is stable afterwards" do
    user = create(:user)

    assert_nil user.claim_key

    key = user.ensure_claim_key!

    assert_match(/\AFY-[0-9A-Z]{4}-[0-9A-Z]{4}\z/, key)
    assert_equal key, user.reload.claim_key
    assert_equal key, user.ensure_claim_key!
  end

  test ".find_by_claim_key accepts what a supporter is likely to type" do
    user = create(:user)
    key = user.ensure_claim_key!

    assert_equal user, User.find_by_claim_key(key)
    assert_equal user, User.find_by_claim_key(key.downcase)
    assert_equal user, User.find_by_claim_key(key.delete("-"))
  end

  test ".find_by_claim_key returns nil for a non-key and for an unclaimed key" do
    create(:user).ensure_claim_key!

    assert_nil User.find_by_claim_key("hello")
    assert_nil User.find_by_claim_key(nil)
    assert_nil User.find_by_claim_key("FY-0000-0000")
  end
  test "a supported fleet must be one the user is an accepted member of" do
    membership = create(:fleet_membership, :accepted)

    assert membership.user.update(supported_fleet: membership.fleet)

    membership.user.supported_fleet = create(:fleet)

    refute membership.user.valid?
    assert_includes membership.user.errors[:supported_fleet],
      membership.user.errors.generate_message(:supported_fleet, :not_a_fleet_of_the_supporter)
  end

  test "a supported fleet can always be cleared" do
    membership = create(:fleet_membership, :accepted)
    membership.user.update!(supported_fleet: membership.fleet)

    assert membership.user.update(supported_fleet: nil)
  end

  # Leaving the fleet must not make every later write to the account fail.
  test "a supported fleet that went stale does not block an unrelated update" do
    membership = create(:fleet_membership, :accepted)
    membership.user.update!(supported_fleet: membership.fleet)
    membership.discard

    user = User.find(membership.user_id)
    user.date_format = User::DATE_FORMATS.keys.last

    assert user.valid?, user.errors.full_messages.to_sentence
    assert user.save
  end
  # A sole admin closing their account destroys the fleet on the way out, and a
  # restricting reference from that same account's row aborted the whole thing.
  test "a supported fleet being deleted clears the choice instead of blocking it" do
    membership = create(:fleet_membership, :accepted)
    membership.user.update!(supported_fleet: membership.fleet)

    membership.fleet.destroy!

    assert_nil membership.user.reload.supported_fleet_id
  end

  test "the hangar default order accepts a vehicle sort and nothing else" do
    user = build(:user, hangar_default_sort: "modelPrice desc")
    assert user.valid?

    user.hangar_default_sort = "password asc"
    assert_not user.valid?
    assert user.errors.added?(:hangar_default_sort, :inclusion, value: "password asc")
  end

  test "a blank hangar default order is stored as none" do
    user = create(:user, hangar_default_sort: "")

    assert_nil user.reload.hangar_default_sort
    assert_nil user.hangar_sorting_params
  end

  test "a chosen hangar default order falls back on the rank for ties" do
    assert_equal ["model_price desc", "rank asc"], build(:user, hangar_default_sort: "modelPrice desc").hangar_sorting_params
    assert_equal ["rank desc"], build(:user, hangar_default_sort: "rank desc").hangar_sorting_params
  end
end

class UserCurrentLocationTest < ActiveSupport::TestCase
  test "a linked place sets the star system it lies in" do
    stanton = create(:location, name: "Stanton System", kind: "system")
    lorville = create(:location, name: "Lorville", kind: "city", system: stanton)
    user = create(:user)

    user.update!(current_location_id: lorville.id)

    assert_equal "Lorville", user.current_system
    assert_equal "STANTON", user.current_system_code
  end

  test "a linked system is its own star system" do
    nyx = create(:location, name: "Nyx System", kind: "system")
    user = create(:user)

    user.update!(current_location_id: nyx.id, current_system: "Nyx System")

    assert_equal "NYX", user.current_system_code
  end

  test "a load that moves a linked place moves the member's system with it" do
    stanton = create(:location, name: "Stanton System", kind: "system")
    nyx = create(:location, name: "Nyx System", kind: "system")
    outpost = create(:location, name: "Outpost 54", kind: "outpost", system: stanton)
    user = create(:user)
    user.update!(current_location_id: outpost.id)

    outpost.update!(system: nyx)

    assert_equal 1, User.refresh_linked_system_codes
    assert_equal "NYX", user.reload.current_system_code
  end

  test "a member who typed a system we carry is linked to it, text kept" do
    stanton = create(:location, name: "Stanton System", kind: "system")
    typed = create(:user)
    typed.update!(current_system: "stanton ")
    elsewhere = create(:user)
    elsewhere.update!(current_system: "Castra")
    specific = create(:user)
    specific.update!(current_system: "Stanton - Lorville")

    assert_equal 1, User.link_typed_systems
    assert_nil specific.reload.current_location_id
    assert_equal [stanton.id, "stanton "], typed.reload.values_at(:current_location_id, :current_system)
    assert_nil elsewhere.reload.current_location_id
  end

  test "text without a link still matches a system by name" do
    user = create(:user)

    user.update!(current_system: "Pyro")

    assert_nil user.current_location_id
    assert_equal "PYRO", user.current_system_code
  end

  test "rejects a username that names a hangar page, in any case" do
    user = build(:user, username: "Stats")

    assert_not user.valid?
    assert user.errors.added?(:username, :route_name)
  end

  test "rejects renaming to a username that names a hangar page" do
    user = create(:user)

    assert_not user.update(username: "wishlist")
  end

  test "keeps a reserved username it already had when other fields change" do
    user = create(:user)
    user.update_column(:username, "preview")

    assert user.update(rsi_handle: "someone")
  end

  # A page added under /hangar/ without reserving its name would quietly shadow
  # the public hangar of a user who already holds that name.
  test "reserves every static page under /hangar/" do
    routes = Rails.root.join("app/frontend/frontend/pages/hangar/routes.ts").read
    pages = routes.scan(%r{path: "([a-z-]+)/"}).flatten.uniq

    assert_not_empty pages
    assert_empty pages - User::RESERVED_USERNAMES
  end
end

class UserDisplayNameTest < ActiveSupport::TestCase
  test "is shown by its display name, or its username without one" do
    user = build(:user, username: "torlek", display_name: " Torlek   Maru ")

    assert_equal "Torlek Maru", user.shown_name

    user.display_name = "   "

    assert_nil user.display_name
    assert_equal "torlek", user.shown_name
  end

  test "drops plaque pictures that name the owner once the name changes" do
    user = create(:user)
    named = create(:vehicle, user:, dedication: "To boldly go")
    captained = create(:vehicle, user:, dedication: "To boldly go", plaque_captain: "Maru")
    [named, captained].each do |vehicle|
      vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")
    end

    user.update!(display_name: "Torlek Maru")

    assert_not named.reload.plaque_image.attached?
    assert captained.reload.plaque_image.attached?
  end

  test "drops plaque pictures that name the owner once they hide" do
    user = create(:user)
    vehicle = create(:vehicle, user:, dedication: "To boldly go")
    vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")

    user.update!(hide_owner: true)

    assert_not vehicle.reload.plaque_image.attached?
  end

  test "keeps plaque pictures when nothing they show changes" do
    user = create(:user)
    vehicle = create(:vehicle, user:, dedication: "To boldly go")
    vehicle.plaque_image.attach(io: file_fixture("test.png").open, filename: "plaque.png", content_type: "image/png")

    user.update!(discord: "maru")

    assert vehicle.reload.plaque_image.attached?
  end

  test "rejects a display name over the limit" do
    user = build(:user, display_name: "a" * (User::DISPLAY_NAME_LIMIT + 1))

    assert_not user.valid?
    assert user.errors.added?(:display_name, :too_long, count: User::DISPLAY_NAME_LIMIT)
  end

  test "shown_avatar is the chosen render while its outfit is the default, the upload otherwise" do
    user = create(:user, :with_avatar, avatar_source: "character_bare")
    drawn_from = create(:outfit, user:)
    user.update!(default_outfit: drawn_from)
    user.character_avatar_bare.attach(io: Rails.root.join("test/fixtures/files/test.png").open, filename: "bare.png")

    assert_equal "bare.png", user.shown_avatar.filename.to_s

    user.change_default_outfit(create(:outfit, user:))
    assert_equal "test.png", user.shown_avatar.filename.to_s

    user.change_default_outfit(drawn_from)
    assert_equal "bare.png", user.reload.shown_avatar.filename.to_s

    user.update!(avatar_source: "character_helmet")
    assert_equal "test.png", user.shown_avatar.filename.to_s
  end
end
