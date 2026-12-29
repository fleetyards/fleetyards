# frozen_string_literal: true

module Api
  module V1
    class BeaconsController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:beacons" }, if: -> { doorkeeper_token.present? || !user_signed_in? }

      helper_method :current_resource_owner

      # Everything the player's client shows in one answer: it asks again on
      # every change.
      def index
        authorize! with: BeaconPolicy

        @own = Beacon.active.includes(PRELOADS).find_by(user_id: current_resource_owner.id)
        @beacons = authorized_scope(Beacon.all, with: BeaconPolicy).includes(PRELOADS)
        @fleets = own_fleets.order(:name)
        @friend_ids = current_resource_owner.friends.ids
        @known_ids = Beacon.known_to(current_resource_owner, @beacons.flat_map { |beacon| beacon.helpers.map(&:user_id) }.uniq)
      end

      def create
        authorize! with: BeaconPolicy

        Beacon.close_expired(current_resource_owner)
        @beacon = Beacon.new(beacon_attributes)

        if saved?
          render :show, status: :created
        else
          render json: ValidationError.new("beacons.create", errors: @beacon.errors), status: :bad_request
        end
      end

      def close
        authorize! with: BeaconPolicy

        @beacon = own_beacon
        return not_found if @beacon.nil?

        if @beacon.close(params[:outcome])
          render json: {success: true}
        else
          render json: ValidationError.new("beacons.close", errors: @beacon.errors), status: :bad_request
        end
      end

      # A beacon the player may not see gets the same 404 as one that is gone.
      def respond
        authorize! with: BeaconPolicy

        @beacon = authorized_scope(Beacon.all, with: BeaconPolicy).find_by(id: params[:id])
        return not_found if @beacon.nil?

        problem = @beacon.respond(current_resource_owner)
        return render :show if problem.nil?

        render json: {code: "beacon_#{problem}", message: I18n.t(:"messages.beacons.#{problem}")}, status: :conflict
      end

      def withdraw
        authorize! with: BeaconPolicy

        Beacon.find_by(id: params[:id])&.withdraw(current_resource_owner)

        render json: {success: true}
      end

      def decline
        authorize! with: BeaconPolicy

        @beacon = own_beacon
        return not_found if @beacon.nil?

        @beacon.decline(User.find_by(id: params[:user_id]))

        render json: {success: true}
      end

      PRELOADS = [{user: User::AVATAR_PRELOADS}, :fleets, {responses: {user: User::AVATAR_PRELOADS}}].freeze
      private_constant :PRELOADS

      private def own_beacon
        Beacon.active.find_by(id: params[:id], user_id: current_resource_owner.id)
      end

      private def own_fleets
        Beacon.fleets_of(current_resource_owner)
      end

      private def saved?
        @beacon.save
      rescue ActiveRecord::RecordNotUnique
        # The same player's other request was faster.
        @beacon.errors.add(:user_id, :taken)
        false
      end

      # Fleets the player is not in are left out, like a squad they have left.
      private def beacon_attributes
        ids = Array(params[:fleet_ids]).uniq
        {
          user: current_resource_owner,
          kind: params[:kind],
          note: params[:note].to_s,
          reward: params[:reward],
          helpers_wanted: params[:helpers_wanted] || 1,
          squad_code: (::Squad.find(::Squad.current_code(current_resource_owner.id))&.code if params[:squad]),
          friends: ActiveModel::Type::Boolean.new.cast(params[:friends]) || false,
          beacon_fleets: own_fleets.where(id: ids).map { |fleet| BeaconFleet.new(fleet:) },
          place: SquadStatus.location(camelized(params[:place])),
          position: BeaconPosition.sanitize(camelized(params[:position])),
          shard: SquadStatus.identifier(params[:shard])
        }
      end

      # Request keys arrive in snake case; what is stored and shared keeps the
      # casing of the squad's live status.
      private def camelized(value)
        value.to_unsafe_h.deep_transform_keys { |key| key.to_s.camelize(:lower) } if value.is_a?(ActionController::Parameters)
      end
    end
  end
end
