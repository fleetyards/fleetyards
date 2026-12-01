# frozen_string_literal: true

require "test_helper"

module Contracts
  class ProgressTest < ActiveSupport::TestCase
    setup do
      @fleet = create(:fleet)
      @destination = create(:fleet_inventory, fleet: @fleet)
      @contractor = create(:user)
      @contract = create(:fleet_contract, :in_progress,
        fleet: @fleet, destination_fleet_inventory: @destination)
      @contract.fleet_contract_items.destroy_all
      @item = create(:fleet_contract_item, fleet_contract: @contract,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)
      create(:fleet_contract_assignment, :lead, fleet_contract: @contract, user: @contractor)
    end

    test "a delivery through a linked transfer counts" do
      deliver(quantity: 240)

      line = progress.lines.first

      assert_equal 240.to_d, line.delivered
      assert_equal 560.to_d, line.remaining
      assert_not line.complete?
    end

    test "a deposit with no transfer counts for nothing" do
      create(:fleet_inventory_item, fleet_inventory: @destination,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      assert_equal 0.to_d, progress.lines.first.delivered
    end

    test "a deposit filed under the contract counts, for whoever contributed it" do
      file_deposit(quantity: 240)

      line = progress.lines.first

      assert_equal 240.to_d, line.delivered
      assert_equal [@contractor.id], line.contributions.map(&:user_id)
      assert_equal 240.to_d,
        Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id).lines.first.delivered
    end

    test "a filed deposit adds up with a linked delivery" do
      deliver(quantity: 300)
      file_deposit(quantity: 200)

      assert_equal 500.to_d, progress.lines.first.delivered
      assert_equal 500.to_d,
        Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id).lines.first.delivered
    end

    test "a deposit filed under another contract counts only there" do
      other = create(:fleet_contract, :in_progress, fleet: @fleet, destination_fleet_inventory: @destination)
      other.fleet_contract_items.destroy_all
      create(:fleet_contract_item, fleet_contract: other,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)
      create(:fleet_inventory_item, fleet_inventory: @destination, fleet_contract: other,
        fleet_contract_contributor: @contractor,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 100)

      assert_equal 0.to_d, progress.lines.first.delivered

      batched = Contracts::Progress.for_all([@contract.reload, other.reload])

      assert_equal 0.to_d, batched.fetch(@contract.id).lines.first.delivered
      assert_equal 100.to_d, batched.fetch(other.id).lines.first.delivered
    end

    test "a deposit filed into the author's hangar destination counts" do
      locker = create(:inventory, holder: @contract.created_by)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)
      create(:inventory_item, inventory: locker, fleet_contract: @contract,
        fleet_contract_contributor: @contractor,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 120)

      assert_equal 120.to_d, progress.lines.first.delivered
      assert_equal 120.to_d,
        Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id).lines.first.delivered
    end

    test "a direct deposit into another inventory counts for nothing" do
      other = create(:fleet_inventory, fleet: @fleet)
      transfer = linked_transfer(destination: other)
      create(:fleet_inventory_item, fleet_inventory: other, inventory_transfer: transfer,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      assert_equal 0.to_d, progress.lines.first.delivered
    end

    test "a transfer addressed to the fleet counts wherever it was accepted" do
      other = create(:fleet_inventory, fleet: @fleet)
      transfer = linked_transfer(destination: other)
      transfer.update_columns(recipient_fleet_id: @fleet.id)
      create(:fleet_inventory_item, fleet_inventory: other, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 300)

      assert_equal 300.to_d, progress.lines.first.delivered
      assert_equal 300.to_d,
        Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id).lines.first.delivered
    end

    test "a transfer addressed to the author counts in whichever of their inventories took it" do
      locker = create(:inventory, holder: @contract.created_by)
      shelf = create(:inventory, holder: @contract.created_by)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)
      transfer = linked_transfer(destination: nil, recipient: @contract.created_by)
      transfer.update!(destination_inventory: shelf)
      create(:inventory_item, inventory: shelf, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 300)

      assert_equal 300.to_d, progress.lines.first.delivered
      assert_equal 300.to_d,
        Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id).lines.first.delivered
    end

    test "a pickup addressed to its courier is not a delivery" do
      locker = create(:inventory, holder: @contract.created_by)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)
      hold = create(:inventory, holder: @contractor)
      transfer = linked_transfer(destination: nil, recipient: @contractor)
      transfer.update!(destination_inventory: hold)
      create(:inventory_item, inventory: hold, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 300)

      assert_equal 0.to_d, progress.lines.first.delivered
    end

    test "a declined transfer leaves nothing at the destination to count" do
      transfer = linked_transfer(state: "declined")
      # A refusal compensates back into the source, so the destination ledger
      # never sees the goods at all -- this asserts the absence directly.
      assert_empty @destination.fleet_inventory_items.where(inventory_transfer: transfer)
      assert_equal 0.to_d, progress.lines.first.delivered
    end

    test "the name is matched case-insensitively" do
      deliver(quantity: 100, name: "titanium")

      assert_equal 100.to_d, progress.lines.first.delivered
    end

    test "a different unit is a different position" do
      deliver(quantity: 100, category: :component, unit: :units)

      assert_equal 0.to_d, progress.lines.first.delivered
    end

    test "a crafting line ignores deposits under its required quality" do
      @contract.update!(kind: :crafting, source_fleet_inventory: nil)
      @item.update!(quality: 500)

      deliver(quantity: 100, quality: 400)
      deliver(quantity: 300, quality: 500)
      deliver(quantity: 200, quality: 900)

      assert_equal 500.to_d, progress.lines.first.delivered
    end

    # "At least" and "exactly" are different requests, and an over-grade
    # delivery answers only the first.
    test "an exact grade refuses anything above it as well as below" do
      @contract.update!(kind: :crafting, source_fleet_inventory: nil)
      @item.update!(quality: 500, quality_match: :exact)

      deliver(quantity: 100, quality: 400)
      deliver(quantity: 300, quality: 500)
      deliver(quantity: 200, quality: 900)

      assert_equal 300.to_d, progress.lines.first.delivered
    end

    # A grade belongs to the goods, not to crafting: a haul can ask for one too,
    # and gating it on the kind meant a stored grade was silently ignored.
    test "a grade is honoured on a contract that is not crafting" do
      @item.update!(quality: 500)

      deliver(quantity: 100, quality: 400)
      deliver(quantity: 300, quality: 900)

      assert_equal 300.to_d, progress.lines.first.delivered
    end

    test "a line with no threshold counts every grade" do
      deliver(quantity: 100, quality: 0)
      deliver(quantity: 100, quality: 900)

      assert_equal 200.to_d, progress.lines.first.delivered
    end

    test "pickup and delivery are kept apart on a transport contract" do
      source = create(:fleet_inventory, fleet: @fleet)
      @contract.update!(kind: :transport, source_fleet_inventory: source)

      # The withdrawal is checked against live stock, so the depot has to be
      # holding the goods before the courier can take them out of it.
      create(:fleet_inventory_item, fleet_inventory: source, entry_type: :deposit,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      pickup = linked_transfer(source: source, destination: nil, recipient: @contractor)
      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :withdrawal, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      deliver(quantity: 150)

      line = progress.lines.first

      assert_equal 400.to_d, line.picked_up
      assert_equal 150.to_d, line.delivered
    end

    # A refused pickup keeps its withdrawal and compensates back into the
    # source, so counting withdrawals alone reports goods as still being in a
    # courier's hold after they came home.
    test "a returned pickup stops counting as picked up" do
      source = create(:fleet_inventory, fleet: @fleet)
      @contract.update!(kind: :transport, source_fleet_inventory: source)

      create(:fleet_inventory_item, fleet_inventory: source, entry_type: :deposit,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      pickup = linked_transfer(source: source, destination: nil, recipient: @contractor,
        state: "declined")

      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :withdrawal, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      assert_equal 400.to_d, progress.lines.first.picked_up

      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      assert_equal 0.to_d, progress.lines.first.picked_up
    end

    test "a partly returned pickup counts only what stayed out" do
      source = create(:fleet_inventory, fleet: @fleet)
      @contract.update!(kind: :transport, source_fleet_inventory: source)

      create(:fleet_inventory_item, fleet_inventory: source, entry_type: :deposit,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      pickup = linked_transfer(source: source, destination: nil, recipient: @contractor)
      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :withdrawal, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)
      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 150)

      assert_equal 250.to_d, progress.lines.first.picked_up
    end

    # A pickup spent across two grades has a return per grade, so subtracting
    # the transfer's whole return from each of them counts it twice.
    test "a return is netted against its own quality grade" do
      source = create(:fleet_inventory, fleet: @fleet)
      @contract.update!(kind: :transport, source_fleet_inventory: source)

      create(:fleet_inventory_item, fleet_inventory: source, entry_type: :deposit,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800, quality: 100)
      create(:fleet_inventory_item, fleet_inventory: source, entry_type: :deposit,
        name: "Titanium", category: :commodity, unit: :scu, quantity: 800, quality: 900)

      pickup = linked_transfer(source: source, destination: nil, recipient: @contractor)

      [100, 900].each do |grade|
        create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
          entry_type: :withdrawal, name: "Titanium", category: :commodity, unit: :scu,
          quantity: 200, quality: grade)
      end

      assert_equal 400.to_d, progress.lines.first.picked_up

      # Only the low grade comes home.
      create(:fleet_inventory_item, fleet_inventory: source, inventory_transfer: pickup,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu,
        quantity: 200, quality: 100)

      assert_equal 200.to_d, progress.lines.first.picked_up
    end

    # The weights divide money, so a deleted inventory must neither move a share
    # onto the wrong person nor take it away from the right one.
    test "a deleted source still credits the contractor it came from" do
      officer = create(:user)
      transfer = linked_transfer(initiated_by: officer, contributor: @contractor)

      create(:fleet_inventory_item, fleet_inventory: @destination, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      assert_equal [@contractor.id], progress.lines.first.contributions.map(&:user_id)

      transfer.update_columns(source_inventory_id: nil)

      assert_equal [@contractor.id], progress.lines.first.contributions.map(&:user_id),
        "the share was lost with the inventory"
    end

    test "the recorded contributor wins over whoever pressed the button" do
      officer = create(:user)
      transfer = linked_transfer(initiated_by: officer, contributor: @contractor)

      create(:fleet_inventory_item, fleet_inventory: @destination, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      assert_equal [@contractor.id], progress.lines.first.contributions.map(&:user_id)
    end

    # Nothing to read and nothing to derive is the one case with no answer.
    test "a transfer with neither a contributor nor a source credits nobody" do
      transfer = linked_transfer

      create(:fleet_inventory_item, fleet_inventory: @destination, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 400)

      transfer.update_columns(source_inventory_id: nil, fleet_contract_contributor_id: nil)

      assert_empty progress.lines.first.contributions
    end

    test "a contract is complete only when every line is" do
      second = create(:fleet_contract_item, fleet_contract: @contract,
        name: "Quantanium", category: :commodity, unit: :scu, quantity: 200)

      deliver(quantity: 800)

      assert_not progress.complete?
      assert_in_delta 0.5, progress.fraction.to_f, 0.0001

      deliver(quantity: 200, name: second.name)

      assert progress.complete?
      assert_in_delta 1.0, progress.fraction.to_f, 0.0001
    end

    test "a delivery into the author's hangar inventory counts" do
      locker = create(:inventory, holder: @contract.created_by)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)
      transfer = linked_transfer(destination: nil, recipient: @contract.created_by)
      transfer.update!(destination_inventory: locker)

      create(:inventory_item, inventory: locker, inventory_transfer: transfer,
        entry_type: :deposit, name: "titanium", category: :commodity, unit: :scu, quantity: 800)
      # The same goods landing in a fleet inventory of the same fleet are not
      # this contract's destination.
      create(:fleet_inventory_item, fleet_inventory: @destination, inventory_transfer: transfer,
        entry_type: :deposit, name: "Titanium", category: :commodity, unit: :scu, quantity: 800)

      assert_equal 800.to_d, progress.lines.first.delivered
      assert progress.complete?

      batched = Contracts::Progress.for_all([@contract.reload]).fetch(@contract.id)

      assert_equal 800.to_d, batched.lines.first.delivered
      assert_equal [@contractor.id], batched.lines.first.contributions.map(&:user_id)
    end

    test "earned amounts pay each line's rate, up to what the line asked for" do
      crew = create(:user)
      create(:fleet_contract_assignment, :accepted, fleet_contract: @contract, user: crew)
      @item.update!(reward_rate: 10)
      create(:fleet_contract_item, fleet_contract: @contract,
        name: "Quantanium", category: :commodity, unit: :scu, quantity: 100, reward_rate: 80)

      deliver(quantity: 600)
      deliver(quantity: 600, user: crew)
      deliver(quantity: 50, name: "Quantanium", user: crew)

      earned = progress.earned_amounts

      assert_equal 4_000.to_d, earned[@contractor.id]
      assert_equal 8_000.to_d, earned[crew.id]
    end

    test "rates divide by what was earned, a fixed reward by the lines' fractions" do
      crew = create(:user)
      create(:fleet_contract_assignment, :accepted, fleet_contract: @contract, user: crew)
      create(:fleet_contract_item, fleet_contract: @contract,
        name: "Quantanium", category: :commodity, unit: :scu, quantity: 100)

      deliver(quantity: 800)
      deliver(quantity: 100, name: "Quantanium", user: crew)

      assert_equal progress.weights, progress.payout_weights

      @contract.fleet_contract_items.find_by!(name: "Titanium").update!(reward_rate: 10)
      @contract.fleet_contract_items.find_by!(name: "Quantanium").update!(reward_rate: 80)
      @contract.update!(reward_type: :per_unit)

      assert_equal({@contractor.id => 8_000.to_d, crew.id => 8_000.to_d}, progress.payout_weights)
    end

    test "the author of a personal contract earns no share of what they pay" do
      author = @contract.created_by
      @contract.update!(destination_fleet_inventory: nil,
        destination_inventory: create(:inventory, holder: author))
      Contracts::Progress.any_instance.stubs(:weights)
        .returns({author.id => 1.to_d, @contractor.id => 1.to_d})

      assert_equal({@contractor.id => 1.to_d}, progress.payout_weights)
    end

    private def progress
      Contracts::Progress.new(@contract.reload)
    end

    private def deliver(quantity:, name: "Titanium", category: :commodity, unit: :scu,
      quality: nil, user: @contractor, initiated_by: nil)
      transfer = linked_transfer(user: user, initiated_by: initiated_by || user)

      create(:fleet_inventory_item, fleet_inventory: @destination, inventory_transfer: transfer,
        entry_type: :deposit, name: name, category: category, unit: unit,
        quantity: quantity, quality: quality)
    end

    private def file_deposit(quantity:, user: @contractor)
      create(:fleet_inventory_item, fleet_inventory: @destination, fleet_contract: @contract,
        fleet_contract_contributor: user,
        name: "Titanium", category: :commodity, unit: :scu, quantity: quantity)
    end

    private def linked_transfer(user: @contractor, source: nil, destination: :default,
      recipient: nil, initiated_by: nil, state: "completed", contributor: nil)
      attributes = {
        fleet_contract: @contract,
        initiated_by: initiated_by || user,
        aasm_state: state,
        source_inventory: nil,
        source_fleet_inventory: nil
      }

      if source.is_a?(::FleetInventory)
        attributes[:source_fleet_inventory] = source
      else
        attributes[:source_inventory] = source || create(:inventory, holder: user)
      end

      attributes[:destination_fleet_inventory] = (destination == :default) ? @destination : destination
      attributes[:recipient] = recipient
      attributes[:fleet_contract_contributor] = contributor
      attributes[:expires_at] = 14.days.from_now if recipient.present?

      create(:inventory_transfer, **attributes)
    end
  end
end
