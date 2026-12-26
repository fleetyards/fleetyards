# frozen_string_literal: true

module Api
  module V1
    module Public
      class WishlistsController < ::Api::PublicBaseController
        self.resource_owner_scopes = HANGAR_READER_SCOPES

        include HangarFiltersConcern

        before_action :set_user
        after_action -> { pagination_header(:vehicles) }, only: %i[show]

        def show
          normalize_sort_params(vehicle_query_params)
          vehicle_query_params["sorts"] = Vehicle.fitted_sorts(
            sorting_params(Vehicle, vehicle_query_params[:sorts], ["name asc", "model_name asc"]),
            public_only: true
          )

          scope = @user.vehicles.wanted.where(loaner: false)

          scope = will_it_fit?(scope) if vehicle_query_params["will_it_fit"].present?

          @q = scope.ransack(vehicle_query_params)
          result = Vehicle.where(
            Vehicle.arel_table[:id].in(@q.result(distinct: true).reorder(nil).select(:id).arel)
          )
            .order(@q.result.order_values)
            .includes({model: :manufacturer}, *Vehicle::LOADOUT_PRELOADS, :launch_port_location, :user)
            .preload({image_attachment: :blob}, Vehicle::PICTURE_PRELOADS)
            .joins(model: :manufacturer)

          @vehicles = result_with_pagination(result, per_page(Vehicle))
        end

        private def set_user
          @user = User.find_by!(normalized_username: params.fetch(:username, "").downcase)

          authorize! @user, to: :wishlist?, with: ::Public::UserPolicy
        end
      end
    end
  end
end
