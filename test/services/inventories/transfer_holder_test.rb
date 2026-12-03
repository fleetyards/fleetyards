# frozen_string_literal: true

require "test_helper"

module Inventories
  class TransferHolderTest < ActiveSupport::TestCase
    setup do
      @officer = create(:user)
      @alice = create(:user)
      @fleet = create(:fleet, officers: [@officer], members: [@alice])
      @user = create(:user)
      @hangar = create(:inventory, holder: @user)
      @depot = create(:fleet_inventory, fleet: @fleet)
      @other_depot = create(:fleet_inventory, fleet: @fleet)

      Flipper.enable_actor(:fleet_logistics, @fleet)

      @entry = create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 20, holder: @alice)
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 5)
    end

    def send_to_user(quantity, **options)
      TransferBuilder.new(source: @depot, actor: @officer, recipient: @user,
        lines: [{position_id: @entry.position.id, quantity:}], **options)
    end

    test "a shipment leaves from the named holder's share" do
      builder = send_to_user(15, source_holder_id: @alice.id)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [@alice.id], builder.transfer.dispatched_entries.pluck(:holder_id)
    end

    test "a shipment without a holder leaves from the unassigned share" do
      assert_not send_to_user(6).call

      builder = send_to_user(5)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [nil], builder.transfer.dispatched_entries.pluck(:holder_id)
    end

    test "a shipment without a holder leaves from the actor's share when it covers every line" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 8, holder: @officer)

      builder = send_to_user(8)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [@officer.id], builder.transfer.dispatched_entries.pluck(:holder_id)
    end

    test "the actor's share covers a line naming a lot only if it holds that lot" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 8, quality: 200, holder: @officer)
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 2, quality: 900)

      builder = TransferBuilder.new(source: @depot, actor: @officer, recipient: @user,
        lines: [{position_id: @entry.position.id, quantity: 2, quality: 900}])

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [[nil, 900]], builder.transfer.dispatched_entries.pluck(:holder_id, :quality)
    end

    test "a lot line and a plain line of one position are covered by the actor only together" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 3, quality: 786, holder: @officer)
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 10, quality: 786)

      builder = TransferBuilder.new(source: @depot, actor: @officer, recipient: @user,
        lines: [{position_id: @entry.position.id, quantity: 2}, {position_id: @entry.position.id, quantity: 3, quality: 786}])

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [nil], builder.transfer.dispatched_entries.pluck(:holder_id).uniq
    end

    test "a position named twice is covered by the actor only if its lines add up" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 4, holder: @officer)

      builder = TransferBuilder.new(source: @depot, actor: @officer, recipient: @user,
        lines: [{position_id: @entry.position.id, quantity: 3}, {position_id: @entry.position.id, quantity: 2}])

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [nil], builder.transfer.dispatched_entries.pluck(:holder_id).uniq
    end

    test "a position id in capitals still finds the actor's share" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 8, holder: @officer)

      builder = TransferBuilder.new(source: @depot, actor: @officer, recipient: @user,
        lines: [{position_id: @entry.position.id.upcase, quantity: 8}])

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [@officer.id], builder.transfer.dispatched_entries.pluck(:holder_id)
    end

    test "a null holder ships the unassigned share even when the actor holds enough" do
      create(:fleet_inventory_item, fleet_inventory: @depot, name: "Medpen", category: :consumable,
        unit: :units, quantity: 8, holder: @officer)

      builder = send_to_user(5, source_holder_id: nil)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [nil], builder.transfer.dispatched_entries.pluck(:holder_id)
    end

    test "a refused shipment goes back to the holder it left" do
      builder = send_to_user(15, source_holder_id: @alice.id)
      builder.call

      resolver = TransferResolver.new(builder.transfer, actor: @user)

      assert resolver.decline, resolver.errors.full_messages.to_sentence

      returned = @depot.fleet_inventory_items.deposit.from_transfers.sole

      assert_equal @alice.id, returned.holder_id
    end

    test "goods arriving in a fleet inventory are unassigned" do
      builder = TransferBuilder.new(source: @depot, actor: @officer, destination: @other_depot,
        source_holder_id: @alice.id, lines: [{position_id: @entry.position.id, quantity: 10}])

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [nil], @other_depot.fleet_inventory_items.pluck(:holder_id)
    end
  end
end
