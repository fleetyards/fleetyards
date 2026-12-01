# frozen_string_literal: true

module Admin
  module Api
    module V1
      class UsersController < ::Admin::Api::BaseController
        deny_api_tokens only: :login_as

        before_action :set_user, only: %i[show update destroy login_as resend_confirmation send_password_reset revoke_rsi_verification]

        rescue_from ActiveRecord::RecordNotFound do |_exception|
          not_found(I18n.t("messages.record_not_found.user", slug: params[:slug]))
        end

        def index
          authorize! with: ::Admin::UserPolicy

          normalize_sort_params(user_query_params)
          user_query_params["sorts"] = sorting_params(User, user_query_params[:sorts])

          q = authorized_scope(User.all).ransack(user_query_params)

          # The payload carries supporter status per row, which is derived from
          # the contributions; without this each row asks for its own.
          @users = q.result(distinct: true)
            .includes(:supporter_contributions)
            .page(page_params)
            .per(per_page(User))
        end

        def show
        end

        def options
          authorize! with: ::Admin::UserPolicy

          user_query_params["sorts"] = "username asc"

          # Not authorized_scope: that scope is all-or-nothing on `users`
          # access, and `options?` already admits the feature admins too.
          @q = User.all.ransack(user_query_params)

          @users = @q.result(distinct: true)
            .page(page_params)
            .per(per_page(User))
        end

        def update
          return if @user.update(user_params.merge(author_id: current_user.id))

          render json: ValidationError.new("user.update", errors: @user.errors), status: :bad_request
        end

        def destroy
          @user.destroy_fleets = ActiveModel::Type::Boolean.new.cast(params[:destroy_fleets])
          return if @user.destroy

          render json: ValidationError.new("user.destroy", errors: @user.errors), status: :bad_request
        end

        def login_as
          sign_in(:user, @user)

          head :no_content
        end

        def resend_confirmation
          @user.resend_confirmation_instructions

          head :no_content
        end

        def send_password_reset
          @user.send_reset_password_instructions

          head :no_content
        end

        def revoke_rsi_verification
          @user.revoke_rsi_handle_verification!

          render :show
        end

        private def set_user
          @user = User.find(params[:id])

          authorize! @user, with: ::Admin::UserPolicy
        end

        private def user_params
          @user_params ||= params.permit(
            :username, :display_name, :email, :rsi_handle, :public_hangar,
            :public_hangar_loaners, :public_wishlist, :hide_owner, :tester, :maintainer, :avatar
          )
        end

        private def user_query_params
          @user_query_params ||= params.permit(q: [
            :id_eq, :search_cont, :username_cont, :username_eq, :email_cont, :rsi_handle_cont, :s, :sorts,
            id_in: [], username_in: [], email_in: [], rsi_handle_in: [], s: [], sorts: []
          ]).fetch(:q, {})
        end
      end
    end
  end
end
