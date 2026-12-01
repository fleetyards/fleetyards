# frozen_string_literal: true

module Contracts
  # Whether a deposit made straight into an inventory may be filed under a
  # contract, and whose goods it then counts as.
  #
  # Only somebody working the contract files one, and only into its
  # destination. Unlike a transfer, nothing else says whose goods a deposit
  # are -- there is no source to read -- so a fleet manager off the crew would
  # otherwise credit themselves, or anyone they named, a share of the reward.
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
      return refuse(:not_its_destination) unless @contract.destination == @inventory
      return refuse(:not_a_contractor) unless @contract.contractor?(@actor)

      true
    end

    # The member a fleet deposit is recorded for, when they work the contract
    # too; otherwise whoever made it. A hangar holds only its holder's goods.
    def contributor_id
      return @member_id if @member_id.present? && !@contract.hangar_destination? &&
        @contract.contractor_assignments.exists?(user_id: @member_id)

      @actor.id
    end

    private def refuse(code)
      @error = code
      false
    end
  end
end
