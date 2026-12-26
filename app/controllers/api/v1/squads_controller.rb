# frozen_string_literal: true

module Api
  module V1
    # Squads live in Redis only; see Squad. A browser session reaches these as
    # well as an OAuth token with game:live, so a squad page on the site itself
    # needs nothing new.
    class SquadsController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:live" }, if: -> { doorkeeper_token.present? || !user_signed_in? }

      def create
        authorize! to: :create?, with: ::SquadPolicy

        @squad = ::Squad.create!(current_resource_owner)

        render status: :created
      end

      # The overlay can join a squad without the site knowing its code, so a
      # page finds it here after a reload.
      def current
        authorize! to: :show?, with: ::SquadPolicy

        @squad = ::Squad.find(::Squad.current_code(current_resource_owner.id))

        return head :no_content unless @squad&.member?(current_resource_owner.id)

        render :show
      end

      # Members only, and a stranger is told the same as for a code that does
      # not exist, so the endpoint cannot confirm a guessed code.
      def show
        authorize! to: :show?, with: ::SquadPolicy

        @squad = ::Squad.find(params[:code])

        not_found unless @squad&.member?(current_resource_owner.id)
      end
    end
  end
end
