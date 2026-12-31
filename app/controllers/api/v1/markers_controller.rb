# frozen_string_literal: true

module Api
  module V1
    # The places a user saved in game, and those others share with them. Writing and
    # removing can be repeated, so a client that was offline can send its changes
    # again without knowing which of them arrived.
    class MarkersController < ::Api::BaseController
      PRELOADS = [:fleets, {location: %i[parent build last_build]}].freeze
      private_constant :PRELOADS

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:markers" }, if: -> { doorkeeper_token.present? || !user_signed_in? }
      before_action -> { authorize! to: :index?, with: MarkerPolicy }

      helper_method :squad_code, :friend_ids, :fleet_ids, :current_resource_owner

      def index
        @markers = own.includes(*PRELOADS).order(created_at: :desc, id: :asc)
        @shared = Marker.shared_with(current_resource_owner)
          .includes(*PRELOADS, user: User::AVATAR_PRELOADS)
          .order(updated_at: :desc, id: :asc).limit(Marker::MAX_SEEN)
        @fleets = own_fleets
        @paths = paths([*@markers, *@shared])
      end

      def update
        return not_found unless uuid?

        @marker = own.find_or_initialize_by(id: params[:id])

        if saved?
          render_marker
        else
          render json: ValidationError.new("markers.update", errors: @marker.errors), status: :bad_request
        end
      end

      def destroy
        own.where(id: params[:id]).destroy_all if uuid?

        render json: {success: true}
      end

      def share
        @marker = own.find_by(id: params[:id]) if uuid?
        return not_found if @marker.nil?

        problem = @marker.share_with(squad: flag(:squad), friends: flag(:friends), fleet_ids: Array(params[:fleet_ids]))
        return render_marker if problem.nil?

        render json: {code: "marker_#{problem}", message: I18n.t(:"messages.markers.#{problem}", count: Marker::MAX_SHARED)}, status: :conflict
      end

      private def own
        authorized_scope(Marker.all, with: MarkerPolicy)
      end

      private def saved?
        @marker.update(marker_attributes)
      rescue ActiveRecord::RecordNotUnique
        # The same request arrived twice at once.
        @marker = own.find_by(id: params[:id]) || @marker
        return @marker.update(marker_attributes) if @marker.persisted?

        @marker.errors.add(:id, :taken)
        false
      end

      private def marker_attributes
        {
          name: params[:name].to_s,
          note: params[:note].to_s,
          kind: params[:kind],
          near: params[:near].presence&.to_s,
          ship: params[:ship].presence&.to_s,
          received: flag(:received),
          position: BeaconPosition.sanitize(position)
        }
      end

      private def flag(name)
        ActiveModel::Type::Boolean.new.cast(params[name]) || false
      end

      # Request keys arrive in snake case; what is stored keeps the client's.
      private def position
        value = params[:position]
        value.to_unsafe_h.deep_transform_keys { |key| key.to_s.camelize(:lower) } if value.is_a?(ActionController::Parameters)
      end

      private def uuid?
        params[:id].to_s.match?(/\A\h{8}(-\h{4}){3}-\h{12}\z/)
      end

      private def render_marker
        @paths = paths([@marker])
        render :show
      end

      private def paths(markers)
        ::Locations::Paths.new(markers.map(&:location)).call
      end

      private def squad_code
        return @squad_code if defined?(@squad_code)

        @squad_code = Marker.squad_of(current_resource_owner)&.code
      end

      private def friend_ids
        @friend_ids ||= current_resource_owner.friends.ids
      end

      private def fleet_ids
        @fleet_ids ||= own_fleets.map(&:id)
      end

      private def own_fleets
        @own_fleets ||= Marker.fleets_of(current_resource_owner).order(:name).to_a
      end
    end
  end
end
