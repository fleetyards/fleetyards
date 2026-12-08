# frozen_string_literal: true

module Api
  module V1
    class MiningReachController < ::Api::PublicBaseController
      skip_verify_authorized only: %i[show]

      def show
        @lasers = MiningReach.lasers
        @modules = MiningReach.modules
        @tools = MiningReach.tools
        @rocks = MiningReach.deposits
      end
    end
  end
end
