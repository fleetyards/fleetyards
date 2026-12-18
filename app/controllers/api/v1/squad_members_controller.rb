# frozen_string_literal: true

module Api
  module V1
    class SquadMembersController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:live" }, if: -> { doorkeeper_token.present? || !user_signed_in? }

      # A wrong code and an expired one get the same 404, so the answer says
      # nothing about which codes were ever handed out.
      def create
        authorize! to: :join?, with: ::SquadPolicy

        @squad = ::Squad.join(params[:squad_code], current_resource_owner)

        not_found if @squad.nil?
      end

      def destroy
        authorize! to: :leave?, with: ::SquadPolicy

        squad = ::Squad.find(params[:squad_code])
        squad.remove(current_resource_owner) if squad&.member?(current_resource_owner.id)

        head :no_content
      end
    end
  end
end
