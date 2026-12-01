# frozen_string_literal: true

require "test_helper"

class FleetContractTest < ActiveSupport::TestCase
  # A fleet's own board art, one attachment per kind. The lookup is by kind so
  # nothing above it deals in three attachment names.
  test "a fleet carries a cover per contract kind" do
    fleet = create(:fleet)

    FleetContract::KINDS.each_key do |kind|
      assert_not_nil fleet.contract_cover_for(kind), "no attachment for #{kind}"
      assert_not fleet.contract_cover_for(kind).attached?
    end

    assert_nil fleet.contract_cover_for("nonsense")
  end

  test "a mission contract names itself after the mission and publishes without goods" do
    contract = create(:fleet_contract, :mission, title: nil,
      game_mission: create(:game_mission, name: "Tactical Strike Group Needed"))

    assert_equal "Run Tactical Strike Group Needed", contract.display_title
    assert_predicate contract, :ready_to_publish?
  end

  test "a mission contract asks for no goods" do
    contract = create(:fleet_contract, :mission)
    line = build(:fleet_contract_item, fleet_contract: contract)

    assert_not line.valid?
    assert_includes line.errors[:base], I18n.t("activerecord.errors.messages.contract_item_on_mission")
  end

  test "a goods draft that keeps its lines cannot become a mission" do
    contract = create(:fleet_contract, :with_item)

    assert_not contract.update(kind: :mission, game_mission: create(:game_mission),
      destination_fleet_inventory: nil)
    assert_includes contract.errors.attribute_names, :fleet_contract_items
  end

  test "only a mission contract carries a mission" do
    assert_not build(:fleet_contract, kind: :mission, destination_fleet_inventory: nil).valid?
    assert_not build(:fleet_contract, game_mission: create(:game_mission)).valid?
  end

  test "a contract cover refuses a vector image" do
    fleet = build(:fleet)
    fleet.transport_contract_cover.attach(
      io: StringIO.new("<svg xmlns='http://www.w3.org/2000/svg'></svg>"),
      filename: "cover.svg", content_type: "image/svg+xml"
    )

    assert_not fleet.valid?
    assert_includes fleet.errors.attribute_names, :transport_contract_cover
  end

  test "a contract has to say how it rewards, even when it pays nothing" do
    contract = build(:fleet_contract, reward_type: nil)

    assert_not contract.valid?
    assert_includes contract.errors.details[:reward_type], {error: :blank}
  end

  test "a fixed reward needs an amount" do
    contract = build(:fleet_contract, reward_type: :fixed, reward: 0)

    assert_not contract.valid?
    assert_includes contract.errors.attribute_names, :reward
  end

  test "a per-unit contract keeps no amount of its own" do
    contract = create(:fleet_contract, reward_type: :per_unit, reward: 5_000)

    assert_equal 0, contract.reload.reward
  end

  test "a per-unit contract needs a rate on every line it arrives with" do
    contract = build(:fleet_contract, reward_type: :per_unit)
    contract.fleet_contract_items.build(name: "Titanium", category: :commodity, unit: :scu, quantity: 100)

    assert_not contract.valid?
    assert_equal [:"fleet_contract_items.reward_rate"], contract.errors.attribute_names
  end

  test "a contract cannot start paying per unit while a line has no rate" do
    contract = create(:fleet_contract, :with_item)

    assert_not contract.update(reward_type: :per_unit)
    assert_includes contract.errors.attribute_names, :fleet_contract_items

    contract.fleet_contract_items.sole.update!(reward_rate: 15)

    assert contract.update(reward_type: :per_unit)
  end

  test "a line of a per-unit contract needs a rate" do
    contract = create(:fleet_contract, reward_type: :per_unit)
    item = build(:fleet_contract_item, fleet_contract: contract, reward_rate: nil)

    assert_not item.valid?
    assert_includes item.errors.attribute_names, :reward_rate
  end

  test "a fixed 0 saved by the previous release reads as no reward" do
    contract = create(:fleet_contract, :published)
    contract.update_columns(reward_type: FleetContract::REWARD_TYPES[:fixed], reward: 0)

    contract = FleetContract.find(contract.id)

    assert_predicate contract, :reward_none?
    assert contract.expire!
    assert_predicate contract.reload, :reward_none?
  end

  test "a contract with no reward drops any amount it was sent" do
    contract = create(:fleet_contract, reward_type: :none, reward: 5_000)

    assert_equal 0, contract.reload.reward
    assert_equal 0, contract.max_reward
  end

  test "a per-unit reward is worth at most each line's rate on what it asks for" do
    contract = create(:fleet_contract, reward_type: :per_unit)
    create(:fleet_contract_item, fleet_contract: contract, name: "Titanium", quantity: 800, reward_rate: 12.5)
    create(:fleet_contract_item, fleet_contract: contract, name: "Gold", quantity: 200, reward_rate: 40)

    assert_equal 18_000, contract.reload.max_reward
  end

  test "a shared rate is named only when every line pays it" do
    contract = create(:fleet_contract, reward_type: :per_unit)
    create(:fleet_contract_item, fleet_contract: contract, name: "Titanium", reward_rate: 12.5)
    gold = create(:fleet_contract_item, fleet_contract: contract, name: "Gold", reward_rate: 12.5)

    assert_equal 12.5, contract.reload.shared_reward_rate

    gold.update!(reward_rate: 40)

    assert_nil contract.reload.shared_reward_rate
  end

  test "a transport contract needs a source inventory and the others must not have one" do
    fleet = create(:fleet)

    transport = build(:fleet_contract, :transport, fleet: fleet)
    assert transport.valid?

    transport.source_fleet_inventory = nil
    assert_not transport.valid?

    procurement = build(:fleet_contract, fleet: fleet,
      source_fleet_inventory: create(:fleet_inventory, fleet: fleet))
    assert_not procurement.valid?
  end

  test "both inventories have to belong to the posting fleet" do
    contract = build(:fleet_contract, destination_fleet_inventory: create(:fleet_inventory))

    assert_not contract.valid?
    assert_includes contract.errors.details[:base].map { |error| error[:error] }, :inventory_not_in_fleet
  end

  test "a contract cannot haul to the inventory it hauls from" do
    fleet = create(:fleet)
    inventory = create(:fleet_inventory, fleet: fleet)

    contract = build(:fleet_contract, :transport, fleet: fleet,
      source_fleet_inventory: inventory, destination_fleet_inventory: inventory)

    assert_not contract.valid?
  end

  test "a contract names exactly one destination" do
    author = create(:user)
    contract = build(:fleet_contract, created_by: author, destination_fleet_inventory: nil)

    assert_not contract.valid?
    assert_includes contract.errors.details[:destination_fleet_inventory].pluck(:error), :blank

    contract.destination_fleet_inventory = create(:fleet_inventory, fleet: contract.fleet)
    contract.destination_inventory = create(:inventory, holder: author)

    assert_not contract.valid?
    assert_includes contract.errors.details[:destination_inventory].pluck(:error), :only_one_destination
  end

  test "a hangar destination is the author's own inventory" do
    author = create(:user)
    contract = build(:fleet_contract, :hangar_destination, created_by: author)

    assert_predicate contract, :valid?
    assert_predicate contract, :hangar_destination?
    assert_equal author, contract.destination_party

    contract.destination_inventory = create(:inventory)

    assert_not contract.valid?
    assert_includes contract.errors.details[:destination_inventory].pluck(:error), :not_the_authors
  end

  test "deleting the hangar destination leaves the contract without one" do
    contract = create(:fleet_contract, :hangar_destination)

    contract.destination_inventory.destroy!

    assert_nil contract.reload.destination
    assert_not contract.ready_to_publish?
  end

  # The foreign key clears the column in the database, so the row arrives
  # without a destination nobody chose to remove -- and has to stay closeable.
  test "a contract whose destination was deleted can still be cancelled or expired" do
    contract = create(:fleet_contract, :in_progress, :hangar_destination)
    contract.destination_inventory.delete

    contract = FleetContract.find(contract.id)

    assert_nil contract.destination
    assert contract.update(description: "Still saveable")
    assert contract.expire!
    assert_predicate contract.reload, :expired?

    fleet_bound = create(:fleet_contract, :in_progress)
    fleet_bound.destination_fleet_inventory.delete

    assert FleetContract.find(fleet_bound.id).cancel!
  end

  # Account deletion destroys the inventories through the association, which
  # the guard against deleting a contract's destination lets through.
  test "deleting the author's account still works while a contract delivers to them" do
    contract = create(:fleet_contract, :in_progress, :hangar_destination)

    assert contract.created_by.destroy

    contract = FleetContract.find(contract.id)

    assert_nil contract.destination
    assert_nil contract.created_by
    assert contract.cancel!
  end

  # Removing a ship detaches its hold rather than destroying it, so a contract
  # delivering into the hold keeps its destination.
  test "removing the vehicle behind a hangar destination keeps the destination" do
    author = create(:user)
    hold = Inventory.provision_for(create(:vehicle, user: author), holder: author)
    contract = create(:fleet_contract, :in_progress, created_by: author,
      destination_fleet_inventory: nil, destination_inventory: hold)

    hold.vehicle.destroy!

    assert_equal hold, contract.reload.destination_inventory
    assert_nil hold.reload.vehicle_id
  end

  test "clearing the destination on purpose is still refused" do
    contract = create(:fleet_contract)

    assert_not contract.update(destination_fleet_inventory: nil)
    assert_includes contract.errors.details[:destination_fleet_inventory].pluck(:error), :blank
  end

  test "the database refuses two destinations" do
    contract = create(:fleet_contract)

    assert_raises(ActiveRecord::StatementInvalid) do
      contract.update_column(:destination_inventory_id, create(:inventory, holder: contract.created_by).id)
    end
  end

  # A contract already says what it wants in its goods; making the author
  # restate that in a title is busywork.
  test "an untitled contract describes itself from its goods" do
    contract = create(:fleet_contract, title: nil)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

    assert_equal "Buy 800 SCU Titanium", contract.reload.display_title
  end

  test "an untitled contract keeps its goods' decimals" do
    contract = create(:fleet_contract, title: nil)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Beryl", category: :commodity, unit: :scu, quantity: "1200.425")

    assert_equal "Buy 1,200.425 SCU Beryl", contract.reload.display_title
  end

  test "the grade it asks for is part of the sentence" do
    contract = create(:fleet_contract, title: nil, kind: :crafting)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Cooler", category: :component, unit: :units, quantity: 4, quality: 500)

    assert_equal "Craft 4 units Cooler at 500+ quality", contract.reload.display_title

    contract.fleet_contract_items.sole.update!(quality_match: :exact)

    assert_equal "Craft 4 units Cooler at exactly 500 quality", contract.reload.display_title
  end

  test "several lines name the first and count the rest" do
    contract = create(:fleet_contract, title: nil)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 800)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Quantanium", category: :commodity, unit: :scu, quantity: 200)

    assert_equal "Buy 800 SCU Titanium and 1 more", contract.reload.display_title
  end

  test "a contract with nothing on it yet still has something to be called" do
    assert_equal "Untitled purchase", create(:fleet_contract, title: nil).display_title
  end

  test "a title the author gave wins over the derived one" do
    contract = create(:fleet_contract, title: "Weekly Daymar run")
    create(:fleet_contract_item, fleet_contract: contract)

    assert_equal "Weekly Daymar run", contract.reload.display_title
  end

  # A derived title moves whenever the goods do, so the slug cannot follow it.
  test "an untitled contract keeps its slug when its goods change" do
    contract = create(:fleet_contract, title: nil)
    slug = contract.slug

    assert_match(/\Aprocurement-[0-9a-f]{8}\z/, slug)

    create(:fleet_contract_item, fleet_contract: contract)
    contract.reload.touch

    assert_equal slug, contract.reload.slug
  end

  test "a renamed contract follows its new title" do
    contract = create(:fleet_contract, title: "First name")

    assert_equal "first-name", contract.slug

    contract.update!(title: "Second name")

    assert_equal "second-name", contract.slug
  end

  test "publishing needs something to deliver" do
    contract = create(:fleet_contract)

    assert_not contract.publish!
    assert contract.draft?

    create(:fleet_contract_item, fleet_contract: contract)

    assert contract.reload.publish!
    assert contract.open?
    assert_not_nil contract.published_at
  end

  test "claiming and releasing move the contract and stamp it" do
    contract = create(:fleet_contract, :published)

    assert contract.claim!
    assert contract.in_progress?
    assert_not_nil contract.claimed_at

    assert contract.release!
    assert contract.open?
    assert_nil contract.claimed_at
  end

  test "the database refuses a second accepted lead" do
    contract = create(:fleet_contract, :in_progress)
    create(:fleet_contract_assignment, :lead, fleet_contract: contract)

    assert_raises ActiveRecord::RecordNotUnique do
      FleetContractAssignment.insert_all!(
        [{
          fleet_contract_id: contract.id, user_id: create(:user).id,
          role: 0, aasm_state: "accepted",
          created_at: Time.current, updated_at: Time.current
        }]
      )
    end
  end

  test "a released lead does not block the next claim" do
    contract = create(:fleet_contract, :in_progress)
    lead = create(:fleet_contract_assignment, :lead, fleet_contract: contract)

    lead.withdraw!

    assert_nothing_raised do
      create(:fleet_contract_assignment, :lead, fleet_contract: contract)
    end
  end

  # Two lines with the same identity would both match the same deposits, so one
  # delivery would satisfy both.
  test "a contract cannot ask for the same position twice" do
    contract = create(:fleet_contract)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 100)

    twin = build(:fleet_contract_item, fleet_contract: contract,
      name: "titanium", category: :commodity, unit: :scu, quantity: 50)

    assert_not twin.valid?
    assert_includes twin.errors.details[:name].map { |error| error[:error] }, :taken
  end

  test "the database refuses a duplicate identity that slips past the validation" do
    contract = create(:fleet_contract)
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 100)

    assert_raises ActiveRecord::RecordNotUnique do
      FleetContractItem.insert_all!(
        [{
          fleet_contract_id: contract.id, name: "TITANIUM",
          category: 0, unit: 0, quantity: 5, position: 9,
          created_at: Time.current, updated_at: Time.current
        }]
      )
    end
  end

  test "the same position in another contract is fine" do
    create(:fleet_contract_item, name: "Titanium", category: :commodity, unit: :scu)

    assert build(:fleet_contract_item, name: "Titanium", category: :commodity, unit: :scu).valid?
  end

  test "the crew limit is counted over the other accepted rows" do
    contract = create(:fleet_contract, :in_progress, crew_limit: 1)
    create(:fleet_contract_assignment, :accepted, fleet_contract: contract)

    second = build(:fleet_contract_assignment, :accepted, fleet_contract: contract)

    assert_not second.valid?
    assert_not contract.accepting_crew?
  end

  test "an accepted crew member may be saved again without tripping its own limit" do
    contract = create(:fleet_contract, :in_progress, crew_limit: 1)
    assignment = create(:fleet_contract_assignment, :accepted, fleet_contract: contract)

    assert assignment.update(approved_by: create(:user))
  end
  # Nothing is written for a form that picked nothing. The column says whether
  # somebody chose a picture, and a default stored in it could not be told apart
  # from a choice that happened to name the same art -- which is how a contract
  # nobody had touched came to outrank the cover its fleet had configured.
  test "a contract with no preset stores none" do
    contract = create(:fleet_contract, :transport)

    assert_nil contract.cover_image_preset
  end

  # The value the model used to write by itself, now only reachable by asking
  # for it -- and it has to survive, or the picker's own tile for this kind
  # would be the one choice that could not be made.
  test "a preset naming the contract's own kind is kept" do
    contract = create(:fleet_contract, :transport, cover_image_preset: "transport")

    assert_equal "transport", contract.cover_image_preset

    contract.reload.update!(title: "Renamed")

    assert_equal "transport", contract.cover_image_preset
  end

  test "a preset the author chose is kept" do
    contract = create(:fleet_contract, :transport, cover_image_preset: "transport_alt1")

    assert_equal "transport_alt1", contract.cover_image_preset
  end

  # Nothing to leave behind any more: a contract that chose nothing carries
  # nothing, so a change of kind has no stale default to clean up after.
  test "changing the kind leaves an unchosen preset alone" do
    contract = create(:fleet_contract, :transport)
    assert_nil contract.cover_image_preset

    contract.update!(kind: :crafting, source_fleet_inventory: nil)

    assert_nil contract.reload.cover_image_preset
  end

  # The picker offers every kind's art, so a stored preset is a picture somebody
  # picked for this job -- a change of kind is not a reason to throw it away.
  test "changing the kind keeps a preset the author picked" do
    contract = create(:fleet_contract, :transport, cover_image_preset: "transport_alt1")

    contract.update!(kind: :crafting, source_fleet_inventory: nil)

    assert_equal "transport_alt1", contract.cover_image_preset
  end

  test "a preset naming another kind is kept as chosen" do
    contract = create(:fleet_contract, :crafting, cover_image_preset: "transport")

    assert_equal "transport", contract.cover_image_preset

    contract.reload.update!(title: "Renamed")

    assert_equal "transport", contract.cover_image_preset
  end

  test "a vector cover is refused" do
    contract = build(:fleet_contract)
    contract.cover_image.attach(
      io: StringIO.new("<svg xmlns='http://www.w3.org/2000/svg'></svg>"),
      filename: "cover.svg",
      content_type: "image/svg+xml"
    )

    assert_not contract.valid?
    assert_includes contract.errors.attribute_names, :cover_image
  end

  test "a raster cover is accepted" do
    contract = build(:fleet_contract)
    contract.cover_image.attach(
      io: file_fixture("test.png").open,
      filename: "cover.png",
      content_type: "image/png"
    )

    assert_predicate contract, :valid?
    assert_predicate contract.cover_image, :attached?
  end
end
