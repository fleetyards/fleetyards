# frozen_string_literal: true

module Api
  module V1
    class FleetInventoryItemsController < ::Api::BaseController
      include FleetInventoryScoped
      include FleetSubscriptionConcern
      include ContractDepositFiling

      after_action -> { pagination_header(:fleet_inventory_items) }, only: %i[index]

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy import]

      before_action :set_fleet
      before_action :check_fleet_logistics_feature
      before_action -> { require_fleet_subscription(:logistics) }
      before_action :set_fleet_inventory
      before_action :set_fleet_inventory_item, only: %i[update destroy]

      def index
        authorize! with: FleetInventoryItemPolicy, context: {fleet: @fleet}

        scope = @fleet_inventory.fleet_inventory_items.preload(:crafted_blueprint, :holder, item: %i[build last_build])

        query_params = params.fetch(:q, {}).permit(:name_cont, :name_eq, :unit_eq, :category_eq, :quality_gteq, :quality_lteq, :position_id_eq, :s)
        normalize_sort_params(query_params)
        query_params["sorts"] = sorting_params(FleetInventoryItem, query_params["sorts"])

        @q = scope.ransack(query_params)
        result = @q.result(distinct: true)

        @fleet_inventory_items = result_with_pagination(result, per_page(FleetInventoryItem))
      end

      def create
        @fleet_inventory_item = @fleet_inventory.fleet_inventory_items.new(fleet_inventory_item_params)
        @fleet_inventory_item.added_by = current_resource_owner.id
        @fleet_inventory_item.holder_id = default_holder_id unless fleet_inventory_item_params.key?(:holder_id)

        authorize! @fleet_inventory_item, context: {fleet: @fleet}

        filed = file_under_contract(@fleet_inventory_item, member_id: @fleet_inventory_item.member_id)

        if filed && @fleet_inventory_item.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_inventory_items.create", errors: @fleet_inventory_item.errors), status: :bad_request
        end
      end

      def update
        authorize! @fleet_inventory_item, context: {fleet: @fleet}

        if @fleet_inventory_item.update(fleet_inventory_item_params)
          render :show
        else
          render json: ValidationError.new("fleet_inventory_items.update", errors: @fleet_inventory_item.errors), status: :bad_request
        end
      end

      def destroy
        authorize! @fleet_inventory_item, context: {fleet: @fleet}

        unless @fleet_inventory_item.destroy
          render json: ValidationError.new("fleet_inventory_items.destroy", errors: @fleet_inventory_item.errors), status: :bad_request
        end
      end

      def import
        authorize! with: FleetInventoryItemPolicy, context: {fleet: @fleet}, to: :create?

        file = params.require(:file)

        importer = InventoryItemCsvImporter.new(@fleet_inventory, file, current_resource_owner)
        result = importer.call

        render json: result, status: :ok
      end

      # A deposit is carried by the member it is for, else by whoever made it,
      # unless the request says otherwise; a holder sent as null is the
      # unassigned share. A member who has left cannot carry anything, so a
      # deposit recorded for one falls to the caller.
      #
      # A withdrawal that names nobody comes out of the caller's own share of
      # that lot -- the grade it names -- when it covers the amount, else out of
      # the unassigned share. One that does know about holders names the
      # holder, or sends null.
      private def default_holder_id
        return default_withdrawal_holder_id if @fleet_inventory_item.withdrawal?

        member_id = @fleet_inventory_item.member_id
        return member_id if member_id.present? && @fleet.fleet_memberships.kept.accepted.exists?(user_id: member_id)

        current_resource_owner.id
      end

      private def default_withdrawal_holder_id
        caller_id = current_resource_owner.id
        caller_id if @fleet_inventory_item.quantity.to_d <= @fleet_inventory_item.lot_held_by(caller_id)
      end

      private def fleet_inventory_item_params
        authorized(params, with: FleetInventoryItemPolicy)
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])

        authorize! @fleet, to: :show?
      end

      private def set_fleet_inventory
        @fleet_inventory = visible_fleet_inventories.find_by!(slug: params[:fleet_inventory_slug])
      end

      private def set_fleet_inventory_item
        @fleet_inventory_item = @fleet_inventory.fleet_inventory_items.find(params[:id])
      end

      private def check_fleet_logistics_feature
        return if feature_enabled?("fleet_logistics", @fleet)

        render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
      end
    end
  end
end
