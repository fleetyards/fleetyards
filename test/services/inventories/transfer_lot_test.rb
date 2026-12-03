# frozen_string_literal: true

require "test_helper"

module Inventories
  # A line picked from one row of the stock list moves that row's lot, not the
  # position's lowest grades.
  class TransferLotTest < ActiveSupport::TestCase
    setup do
      @user = create(:user)
      @hangar = create(:inventory, holder: @user)
      @locker = create(:inventory, holder: @user)
    end

    test "a line naming a grade moves only that grade" do
      gold(quantity: 0.11, quality: 120)
      gold(quantity: 0.36, quality: 300)
      entry = gold(quantity: 0.606, quality: 786)

      builder = move(position_id: entry.position.id, quantity: 0.606, quality: 786)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [[786, 0.606]], dispatched(builder)
      assert_equal [[786, 0.606]], stock(@locker)
      assert_equal [[120, 0.11], [300, 0.36]], stock(@hangar)
    end

    test "a named grade is checked against that grade alone" do
      gold(quantity: 5, quality: 120)
      entry = gold(quantity: 1, quality: 786)

      builder = move(position_id: entry.position.id, quantity: 2, quality: 786)

      refute builder.call
      assert builder.errors[:quantity].any?
      assert_equal [[120, 5.0], [786, 1.0]], stock(@hangar)
    end

    test "a grade the position does not hold is refused" do
      entry = gold(quantity: 5, quality: 120)

      builder = move(position_id: entry.position.id, quantity: 1, quality: 500)

      refute builder.call
      assert builder.errors[:quantity].any?
    end

    test "a null grade names the ungraded lot" do
      gold(quantity: 3, quality: 700)
      entry = gold(quantity: 2, quality: nil)

      builder = move(position_id: entry.position.id, quantity: 2, quality: nil)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [[nil, 2.0]], dispatched(builder)
    end

    test "a line naming no lot is still spent across the grades, lowest first" do
      gold(quantity: 1, quality: 786)
      entry = gold(quantity: 1, quality: 120)

      builder = move(position_id: entry.position.id, quantity: 1.5)

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [[120, 1.0], [786, 0.5]], dispatched(builder)
    end

    test "a crafted lot is told apart by the grades it was made from" do
      component = create(:component, name: "Bulwark")
      blueprint = create(:blueprint, craftable: component)
      slot = create(:blueprint_cost_slot, build: blueprint.build, position: 1)
      create(:blueprint_cost_modifier, slot:)
      blueprint.reload

      create(:inventory_item, :component, inventory: @hangar, name: "Bulwark", item: component,
        quantity: 2, crafted_blueprint: blueprint, crafted_qualities: {1 => 300})
      entry = create(:inventory_item, :component, inventory: @hangar, name: "Bulwark", item: component,
        quantity: 1, crafted_blueprint: blueprint, crafted_qualities: {1 => 900})

      builder = move(position_id: entry.position.id, quantity: 1, quality: entry.quality,
        crafted_blueprint_id: blueprint.id, crafted_qualities: {"1" => 900})

      assert builder.call, builder.errors.full_messages.to_sentence
      assert_equal [{"1" => 900}], builder.transfer.dispatched_entries.map(&:crafted_qualities)
    end

    private def gold(quantity:, quality:)
      create(:inventory_item, inventory: @hangar, name: "Gold", category: :commodity, unit: :scu,
        quantity:, quality:)
    end

    private def move(**line)
      TransferBuilder.new(source: @hangar, actor: @user, destination: @locker, lines: [line])
    end

    private def dispatched(builder)
      builder.transfer.dispatched_entries.map { |entry| [entry.quality, entry.quantity.to_f] }.sort_by(&:to_s)
    end

    private def stock(inventory)
      inventory.reload.current_stock.map { |row| [row.quality, row.net_quantity.to_f] }.sort_by(&:to_s)
    end
  end
end
