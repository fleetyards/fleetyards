# frozen_string_literal: true

module Api
  module V1
    # The user's own kill-on-sight list. Entries are addressed by player name and
    # both writes can be repeated, so a client that was offline can send its
    # changes again without knowing which of them arrived.
    class EnemiesController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "game:enemies" }, if: -> { doorkeeper_token.present? || !user_signed_in? }

      def index
        authorize! with: EnemyPolicy

        @enemies = authorized_scope(Enemy.all, with: EnemyPolicy).order(added_at: :desc, name: :asc)
      end

      def update
        @enemy = find_or_build

        authorize! @enemy, to: :update?, with: EnemyPolicy

        if saved?
          render :show
        else
          render json: ValidationError.new("enemies.update", errors: @enemy.errors), status: :bad_request
        end
      end

      def destroy
        authorize! to: :index?, with: EnemyPolicy

        authorized_scope(Enemy.all, with: EnemyPolicy).named(params[:name]).destroy_all

        render json: {success: true}
      end

      private def find_or_build
        enemies = current_resource_owner.enemies
        enemies.named(params[:name]).first || enemies.new(name: params[:name], added_at: added_at)
      end

      private def saved?
        @enemy.update(params.permit(:note))
      rescue ActiveRecord::RecordNotUnique
        # Another request added the same player in the meantime.
        @enemy = find_or_build
        @enemy.update(params.permit(:note))
      end

      # When the player was added on the client, which may have been offline.
      private def added_at
        [Time.zone.parse(params[:added_at].to_s), Time.current].compact.min
      rescue ArgumentError
        Time.current
      end
    end
  end
end
