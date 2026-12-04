# frozen_string_literal: true

module Api
  module V1
    # The wallet and tracked contract the game sync last stored. Owner-only; an
    # OAuth client sees only the parts its scopes cover.
    class HangarGameStatesController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:wallet", "game:contract" },
        unless: -> { warden.authenticate?(scope: :user) }

      def show
        authorize! with: ::HangarPolicy

        @game_state = current_resource_owner.game_state || current_resource_owner.build_game_state
        @wallet_visible = visible?("game:wallet")
        @contract_visible = visible?("game:contract")
      end

      private def visible?(scope)
        warden.authenticate?(scope: :user) || doorkeeper_token.includes_scope?(scope)
      end
    end
  end
end
