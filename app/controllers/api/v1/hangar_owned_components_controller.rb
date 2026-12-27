# frozen_string_literal: true

module Api
  module V1
    class HangarOwnedComponentsController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "hangar", "hangar:read" },
        unless: :user_signed_in?

      def index
        authorize! with: ::HangarInventoryItemPolicy, to: :index?

        @lots = ::OwnedComponents.new(current_resource_owner).lots
      end
    end
  end
end
