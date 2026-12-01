# frozen_string_literal: true

module Api
  module V1
    # Where the caller can deliver as contract work: the destination of every
    # contract they hold an accepted seat on and that is still being worked.
    #
    # A destination held by somebody else -- a contract author's own inventory
    # -- is offered by name only. Naming it on a transfer is the one thing it is
    # good for, and even that only under this contract.
    #
    # The caller's own destination is listed as well, though they could pick the
    # inventory itself: only a transfer naming the contract counts towards it.
    class HangarContractDestinationsController < ::Api::BaseController
      include InventoryTransfersFeatureConcern

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: :user_signed_in?

      def index
        authorize! with: HangarInventoryPolicy, to: :index?

        fleet_ids = current_resource_owner.fleet_memberships.kept.accepted.select(:fleet_id)

        contracts = ::FleetContract.in_progress
          .worked_by(current_resource_owner)
          .where(fleet_id: fleet_ids)
          .includes(:fleet, :destination_fleet_inventory, :destination_inventory, :fleet_contract_items)
          .order(:created_at)

        # Each destination by its own inventory's flag as well, the one the
        # transfer endpoints ask: a target a delivery would be refused at is
        # not a target.
        @targets = contracts.select do |contract|
          contract.destination.present? &&
            feature_enabled?("fleet_contracts", contract.fleet) &&
            inventory_feature_enabled?(contract.destination) &&
            recipient_can_receive?(contract)
        end
      end

      # Only a hangar destination is named on the transfer itself; a fleet's is
      # addressed to the fleet, which always answers.
      private def immediate_delivery?(contract)
        contract.hangar_destination? && authorizer.may_deposit_into?(contract.destination)
      end
      helper_method :immediate_delivery?

      # A delivery the caller cannot make directly waits for the recipient, and
      # the gate refuses it unless the recipient can receive transfers at all.
      private def recipient_can_receive?(contract)
        return true if authorizer.may_deposit_into?(contract.destination)

        ::Inventories::TransferGate.new(sender: current_resource_owner, recipient: contract.destination_party)
          .recipient_feature_enabled?
      end

      private def authorizer
        @authorizer ||= ::Inventories::TransferAuthorizer.new(current_resource_owner)
      end
    end
  end
end
