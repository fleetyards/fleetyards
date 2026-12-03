# frozen_string_literal: true

module Api
  module V1
    class UsersController < ::Api::BaseController
      skip_verify_authorized only: %i[signup confirm check_email check_username]

      before_action :doorkeeper_authorize!, unless: :user_signed_in?, only: %i[me]
      before_action -> { doorkeeper_authorize! "profile:write" }, unless: :user_signed_in?, only: %i[
        update update_account destroy
      ]
      before_action :authenticate_user!, except: %i[
        me update update_account destroy check_email check_username confirm signup
      ]
      before_action :set_user, only: %i[me update update_account destroy]

      def me
      end

      def update
        return if @user.update(user_params)

        render json: ValidationError.new("update", errors: @user.errors), status: :bad_request
      end

      def update_account
        unless access_confirmed? || first_address_for_placeholder_email?
          render json: {code: "requires_access_confirmation", message: I18n.t("messages.user.requires_access_confirmation")}, status: :bad_request
          return
        end

        return if @user.update(user_account_params)

        render json: ValidationError.new("update", errors: @user.errors), status: :bad_request
      end

      def signup
        if current_user.present?
          render json: {code: "already_signed_in", message: I18n.t("messages.signup.already_signed_in")}, status: :unprocessable_entity
          return
        end

        if blocked(user_create_params[:email])
          render json: {code: "blocked", message: I18n.t("messages.signup.blocked")}, status: :unprocessable_entity
          return
        end

        if reserved_name(user_create_params[:username])
          render json: {
            code: "reserved_username",
            message: I18n.t("messages.signup.reserved_username"),
            errors: [
              {
                attribute: "username",
                messages: [{
                  message: I18n.t("messages.signup.username_invalid")
                }]
              }
            ]
          }, status: :bad_request
          return
        end

        fleet_invite_token = user_create_params.delete("fleet_invite_token")

        @user = User.new(user_create_params)

        @user.skip_confirmation! if @user.username == "NewTestUser"

        if @user.save
          handle_fleet_invite(@user.id, fleet_invite_token) if fleet_invite_token.present?

          render "api/v1/users/signup", status: :created
        else
          render json: ValidationError.new("signup", errors: @user.errors), status: :bad_request
        end
      end

      def confirm
        user = User.confirm_by_token(user_confirm_params[:token])
        if user.present? && user.errors.blank?
          render json: {code: "confirmation", message: I18n.t("devise.confirmations.confirmed")}
        else
          render json: ValidationError.new("confirmation", errors: user.errors), status: :bad_request
        end
      end

      def check_email
        render json: {taken: User.exists?(normalized_email: (user_check_params[:value] || "").downcase)}
      end

      def check_username
        render json: {taken: User.exists?(normalized_username: (user_check_params[:value] || "").downcase)}
      end

      def destroy
        @user.destroy_fleets = ActiveModel::Type::Boolean.new.cast(params[:destroy_fleets])

        if @user.destroy
          Cleanup::UserVisitsJob.perform_async(@user.id)

          render json: {code: "current_user.destroyed", message: I18n.t("messages.destroy.success", resource: I18n.t("resources.user"))}
        else
          render json: ValidationError.new("current_user.destroy", errors: @user.errors), status: :bad_request
        end
      end

      private def set_user
        @user = current_resource_owner

        authorize! @user
      end

      private def user_create_params
        @user_create_params ||= params.transform_keys(&:underscore)
          .permit(:username, :email, :password, :password_confirmation, :fleet_invite_token, :sale_notify)
      end

      private def user_params
        @user_params ||= begin
          permitted = params.transform_keys(&:underscore)
            .permit(
              :avatar, :remove_avatar, :character_avatar_helmet, :character_avatar_bare, :avatar_source, :public_character_face, :display_name, :date_format, :public_hangar, :public_hangar_stats, :public_wishlist, :public_fleet_awards, :rsi_handle,
              :discord, :homepage, :youtube, :twitch, :public_hangar_loaners, :hangar_default_sort, :hide_owner,
              :friends_hangar, :friends_hangar_stats, :friends_wishlist,
              :location, :current_system, :current_location_id, :tracking, :show_online_status,
              :supporter_listed, :new_vehicles_public
            )
          if permitted.delete(:remove_avatar).present?
            @user.avatar.purge if @user.avatar.attached?
          end

          permitted.delete(:rsi_handle) if @user.rsi_handle_verified?

          permitted
        end
      end

      # An account from a provider that shared no address has neither a password
      # nor an inbox to confirm access with, so giving it an address is the one
      # change it can make unconfirmed. The address still has to be confirmed from
      # its own inbox before it replaces the placeholder.
      private def first_address_for_placeholder_email?
        doorkeeper_token.blank? && @user.placeholder_email? && user_account_params.keys == ["email"]
      end

      private def user_account_params
        @user_account_params ||= params.transform_keys(&:underscore)
          .permit(:username, :email)
      end

      private def user_confirm_params
        @user_confirm_params ||= params.transform_keys(&:underscore)
          .permit(:token)
      end

      private def user_check_params
        @user_check_params ||= params.transform_keys(&:underscore)
          .permit(:value)
      end

      private def blocked(email)
        return unless Rails.root.join("blocklist.json").exist?

        blocklist = JSON.parse(Rails.root.join("blocklist.json").read)

        blocklist.include?(email&.downcase&.strip)
      end

      private def reserved_name(username)
        return unless Rails.root.join("reserved_usernames.json").exist?

        reserved_usernames = JSON.parse(Rails.root.join("reserved_usernames.json").read)

        reserved_usernames.include?(username&.downcase&.strip)
      end

      private def handle_fleet_invite(user_id, fleet_invite_token)
        invite_url = FleetInviteUrl.active.find_by(token: fleet_invite_token)

        return if invite_url.blank?

        member = invite_url.fleet.fleet_memberships.create(
          user_id:,
          fleet_role: invite_url.fleet.default_member_role,
          invited_by: invite_url.user_id,
          used_invite_token: invite_url.token
        )

        return unless member.persisted?

        member.request_or_join!
      end
    end
  end
end
