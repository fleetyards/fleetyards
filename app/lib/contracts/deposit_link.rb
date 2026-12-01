# frozen_string_literal: true

module Contracts
  # Whether a deposit made straight into an inventory may be filed under a
  # contract, and whose goods it then counts as.
  #
  # The same people `TransferLink` lets file a transfer: somebody working the
  # contract, or -- for a fleet's own inventory only -- somebody who answers for
  # the fleet. Where the deposit lands is the entry's own validation.
  #
  # A refused link is an error, never a deposit quietly filed under nothing, so
  # a contractor sees at once that it will not count.
  class DepositLink
    attr_reader :error

    def initialize(contract:, actor:, inventory:, member_id: nil)
      @contract = contract
      @actor = actor
      @inventory = inventory
      @member_id = member_id
    end

    def call
      return refuse(:contract_not_found) if @contract.blank?
      return refuse(:contract_not_open) unless @contract.in_progress? && !@contract.mission?
      return refuse(:not_a_contractor) unless may_act?

      true
    end

    # The member a fleet deposit is recorded for, while they are still in the
    # fleet; otherwise whoever made it. A hangar holds only its holder's goods.
    def contributor_id
      return @actor.id if @contract.hangar_destination?

      fleet = @inventory.fleet
      return @member_id if @member_id.present? &&
        fleet.fleet_memberships.kept.accepted.exists?(user_id: @member_id)

      @actor.id
    end

    # Into the author's own inventory only for those working it: a fleet
    # manager may otherwise act on any contract, and would file fleet stock into
    # a member's private inventory as contract work.
    private def may_act?
      return false if @actor.blank?
      return true if @contract.contractor?(@actor)
      return false if @contract.hangar_destination?

      membership = @actor.fleet_memberships.kept.find_by(fleet_id: @contract.fleet_id)
      membership&.accepted? && membership.has_access?(TransferLink::MANAGE_PRIVILEGES)
    end

    private def refuse(code)
      @error = code
      false
    end
  end
end
