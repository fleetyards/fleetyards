# frozen_string_literal: true

require "test_helper"

module Contracts
  class DepositLinkTest < ActiveSupport::TestCase
    setup do
      @lead = create(:user)
      @officer = create(:user)
      @stranger = create(:user)
      @fleet = create(:fleet, admins: [@officer], members: [@lead, @stranger])
      @depot = create(:fleet_inventory, fleet: @fleet)
      @contract = create(:fleet_contract, :in_progress, fleet: @fleet, destination_fleet_inventory: @depot)
      create(:fleet_contract_assignment, :lead, fleet_contract: @contract, user: @lead)
    end

    test "a contractor may file a deposit and is its contributor" do
      subject = link(actor: @lead)

      assert subject.call
      assert_equal @lead.id, subject.contributor_id
    end

    test "a manager may file into a fleet destination without being on the crew" do
      assert link(actor: @officer).call
    end

    test "a fleet deposit made for a member counts as theirs" do
      assert_equal @lead.id, link(actor: @officer, member_id: @lead.id).contributor_id
    end

    test "a fleet deposit made for somebody outside the fleet counts as the caller's" do
      assert_equal @officer.id, link(actor: @officer, member_id: create(:user).id).contributor_id
    end

    test "a member who is neither is refused" do
      subject = link(actor: @stranger)

      assert_not subject.call
      assert_equal :not_a_contractor, subject.error
    end

    test "a contract that is not being worked is refused" do
      @contract.update_columns(aasm_state: "published")
      subject = link(actor: @lead)

      assert_not subject.call
      assert_equal :contract_not_open, subject.error
    end

    test "no contract is refused" do
      subject = DepositLink.new(contract: nil, actor: @lead, inventory: @depot)

      assert_not subject.call
      assert_equal :contract_not_found, subject.error
    end

    # A manager may act on any contract, but filing into a member's private
    # inventory is for those working it.
    test "a manager off the crew cannot file into the author's hangar" do
      locker = create(:inventory, holder: @contract.created_by)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)

      assert_not link(actor: @officer, inventory: locker).call
      assert link(actor: @lead, inventory: locker).call
    end

    test "the author working their own contract files into their own hangar" do
      author = @contract.created_by
      create(:fleet_membership, fleet: @fleet, user: author, aasm_state: :accepted,
        fleet_role: @fleet.fleet_roles.ranked.last)
      locker = create(:inventory, holder: author)
      @contract.update!(destination_fleet_inventory: nil, destination_inventory: locker)
      create(:fleet_contract_assignment, :accepted, fleet_contract: @contract, user: author)

      subject = link(actor: author, inventory: locker)

      assert subject.call
      assert_equal author.id, subject.contributor_id
    end

    private def link(actor:, inventory: @depot, member_id: nil)
      DepositLink.new(contract: @contract, actor:, inventory:, member_id:)
    end
  end
end
