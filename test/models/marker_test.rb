# frozen_string_literal: true

require "test_helper"

class MarkerTest < ActiveSupport::TestCase
  setup { Squad.reset! }
  teardown { Squad.reset! }

  test "stops at the limit, but can still be changed" do
    user = create(:user)
    row = build(:marker, user:).attributes.slice("user_id", "name", "kind", "position")
    Marker.insert_all!(Array.new(Marker::MAX_PER_USER) { row })

    assert build(:marker, user:).tap(&:validate).errors.added?(:base, :marker_limit_reached, count: Marker::MAX_PER_USER)
    assert_predicate user.markers.first.tap { it.note = "changed" }, :valid?
  end

  test "goes with the user" do
    marker = create(:marker)
    marker.user.destroy!

    assert_not Marker.exists?(marker.id)
  end

  test "is shared while both are in the squad it was shared with" do
    owner, mate, outsider = create_list(:user, 3)
    squad = Squad.create!(owner)
    Squad.join(squad.code, mate)
    marker = create(:marker, user: owner)
    create(:marker, user: owner)
    assert_empty Marker.shared_with(mate)

    assert_nil marker.share_with(squad: true)
    assert_equal [marker], Marker.shared_with(mate).to_a
    assert_empty Marker.shared_with(owner)
    assert_empty Marker.shared_with(outsider)

    # Another squad is another decision.
    other = Squad.create!(owner)
    Squad.join(other.code, outsider)
    assert_empty Marker.shared_with(mate)
    assert_empty Marker.shared_with(outsider)
  end

  test "needs a squad to be shared, and only so many can be" do
    marker = create(:marker)
    assert_equal :no_squad, marker.share_with(squad: true)

    squad = Squad.create!(marker.user)
    row = marker.attributes.slice("user_id", "name", "kind", "position").merge("squad_code" => squad.code)
    Marker.insert_all!(Array.new(Marker::MAX_SHARED) { row })
    assert_equal :too_many, marker.share_with(friends: true)
    assert_nil marker.share_with
  end

  test "is shared with friends while they are friends" do
    owner, friend, outsider = create_list(:user, 3)
    friendship = create(:friendship, :accepted, requester: friend, addressee: owner)
    marker = create(:marker, user: owner)

    assert_nil marker.share_with(friends: true)
    assert_equal [marker], Marker.shared_with(friend).to_a
    assert_empty Marker.shared_with(outsider)

    friendship.destroy!
    assert_empty Marker.shared_with(friend)
  end

  test "is shared with the fleets the owner is in, until either leaves" do
    owner, mate, outsider = create_list(:user, 3)
    fleet, other = create_list(:fleet, 2)
    [owner, mate].each { create(:fleet_membership, :accepted, fleet:, user: it) }
    create(:fleet_membership, :accepted, fleet: other, user: outsider)
    invited = create(:fleet_membership, fleet:).user
    marker = create(:marker, user: owner)

    assert_nil marker.share_with(fleet_ids: [fleet.id, other.id])
    assert_equal [fleet], marker.reload.fleets.to_a
    assert_equal [marker], Marker.shared_with(mate).to_a
    [outsider, invited, owner].each { assert_empty Marker.shared_with(it) }

    # Joining again does not take it up again.
    owner.fleet_memberships.find_by!(fleet:).destroy!
    create(:fleet_membership, :accepted, fleet:, user: owner)
    assert_empty Marker.shared_with(mate)
    assert_empty Marker.shared_by(owner)
  end

  test "sharing replaces whom it was shared with, and lists it once" do
    owner, mate = create_list(:user, 2)
    fleet = create(:fleet)
    [owner, mate].each { create(:fleet_membership, :accepted, fleet:, user: it) }
    create(:friendship, :accepted, requester: owner, addressee: mate)
    Squad.join(Squad.create!(owner).code, mate)
    marker = create(:marker, user: owner)

    marker.share_with(squad: true, friends: true, fleet_ids: [fleet.id])
    assert_equal [marker], Marker.shared_with(mate).to_a
    marker.share_with(friends: true)
    assert_equal [nil, true, []], [marker.squad_code, marker.friends, marker.fleets.reload.to_a]
    marker.share_with
    assert_empty Marker.shared_with(mate)
  end

  test "finds the place it was saved near on its own planet" do
    system = create(:location, sc_key: "NyxSolarSystem", name: "Nyx", kind: "system")
    planet = create(:location, sc_key: "Nyx1", name: "Nyx I", kind: "planet", parent: system)
    other = create(:location, sc_key: "Nyx2", name: "Nyx II", kind: "planet", parent: system)
    levski = create(:location, sc_key: "Nyx1_Levski", name: "Levski", kind: "city", parent: planet)
    create(:location, sc_key: "Nyx2_Camp", name: "Camp", kind: "outpost", parent: other)
    position = build(:marker).position

    {
      "Levski · Nyx I" => levski,
      # On another planet, or a name in another language.
      "Camp · Nyx I" => planet,
      "Höhle" => planet,
      nil => planet
    }.each { |near, location| assert_equal location, create(:marker, near:).location, near.inspect }
    assert_equal system, create(:marker, position: position.merge("body" => nil)).location
    assert_nil create(:marker, position: position.merge("system" => "pyro", "body" => nil)).location
  end
end
