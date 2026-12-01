# frozen_string_literal: true

module Admin
  module Api
    module V1
      class ApiTokensController < ::Admin::Api::BaseController
        # A token that could mint tokens could outlive its own revocation.
        deny_api_tokens

        def index
          owner = params[:id].present? ? AdminUser.find(params[:id]) : current_admin_user

          authorize! owner, with: ::Admin::ApiTokenPolicy

          @api_tokens = owner.api_tokens.order(created_at: :desc)
        end

        def create
          @api_token = current_admin_user.api_tokens.new(api_token_params).generate

          authorize! @api_token, with: ::Admin::ApiTokenPolicy

          return render :create, status: :created if @api_token.save

          render json: ValidationError.new("api_tokens.create", errors: @api_token.errors), status: :bad_request
        end

        def destroy
          @api_token = AdminApiToken.find(params[:id])

          authorize! @api_token, with: ::Admin::ApiTokenPolicy

          @api_token.revoke!

          render :show
        end

        private def api_token_params
          @api_token_params ||= params.permit(:name, :access_level, :expires_in_days, resource_access: [])
        end
      end
    end
  end
end
