# frozen_string_literal: true

module Admin
  module Api
    class BaseController < ActionController::API
      include ActionController::Caching
      include ActionPolicy::Controller
      include RansackHelper
      include Pagination
      include PresenceReadableConcern
      include RejectsInvalidSignedIds

      helper_method :combined_fragment_cache_key
      helper_method :view_cache_dependencies

      respond_to :json

      skip_before_action :track_ahoy_visit

      before_action :set_locale
      before_action :authenticate_admin_user!
      before_action :set_paper_trail_whodunnit
      before_action :attribute_flag_changes

      verify_authorized

      authorize :user, through: :current_admin_user

      class_attribute :api_token_denied_actions, default: [].freeze

      # Endpoints that could widen what a token reaches -- taking over the
      # admin's account, impersonating a user, minting OAuth apps or tokens --
      # refuse token requests whatever resources the token lists.
      def self.deny_api_tokens(only: nil)
        self.api_token_denied_actions = only ? Array(only).map(&:to_s).freeze : :all
      end

      rescue_from ActionPolicy::Unauthorized do |exception|
        render json: {code: "forbidden", message: exception.result.message}, status: :forbidden
      end

      rescue_from ActionController::InvalidAuthenticityToken do |_exception|
        render json: {code: "invalid_authenticity_token", message: I18n.t("error_pages.unprocessable_entity")}, status: :unprocessable_entity
      end

      rescue_from ActiveRecord::RecordNotFound do |_exception|
        render json: {code: "not_found", message: I18n.t("errors.not_found.message")}, status: :not_found
      end

      # A request carrying a Bearer token is decided by the token alone. Falling
      # back to the session would let a stale or foreign token ride along on a
      # browser's cookie and read as whichever admin is signed in.
      def authenticate_admin_user!(opts = {})
        return super if bearer_secret.nil?

        @token_admin_user = nil
        token = AdminApiToken.find_by_secret(bearer_secret)

        # Only a secret no token has counts towards the guessing ban; a
        # retired token still polling must not lock out its host's new one.
        AdminApiToken.record_failed_attempt(request.remote_ip) if token.nil?

        if token.nil? || !token.usable?
          render json: {code: "api_token.invalid", message: I18n.t("errors.admin_api_token.invalid")}, status: :unauthorized
        elsif api_token_denied?
          render json: {code: "api_token.not_allowed", message: I18n.t("errors.admin_api_token.not_allowed")}, status: :forbidden
        elsif !token.allows_method?(request.method)
          render json: {code: "api_token.read_only", message: I18n.t("errors.admin_api_token.read_only")}, status: :forbidden
        else
          token.admin_user.api_token = token
          @token_admin_user = token.admin_user
          token.touch_usage!(request.remote_ip)
        end
      end

      # Set once token authentication has run, even to nil, so an action that
      # skips it (signing in) still reads the session.
      def current_admin_user
        return @token_admin_user if defined?(@token_admin_user)

        super
      end

      private def bearer_secret
        return @bearer_secret if defined?(@bearer_secret)

        scheme, secret = request.authorization.to_s.split(" ", 2)
        @bearer_secret = (scheme&.casecmp?("Bearer") && secret.to_s.strip.presence) || nil
      end

      private def api_token_denied?
        denied = self.class.api_token_denied_actions
        denied == :all || denied.include?(action_name)
      end

      private def set_paper_trail_whodunnit
        PaperTrail.request.whodunnit = proc { current_admin_user&.id }
      end

      # Who FeatureFlags::AuditSubscriber credits a flag change to. The
      # subscriber sees only the flag and the gate, so the actor has to be put
      # somewhere it can reach — the same problem, and the same answer, as the
      # whodunnit above.
      #
      # Set for every admin request rather than only the features controller: a
      # flag written from an admin session is an admin's doing wherever the
      # write happens to live.
      private def attribute_flag_changes
        FeatureFlags::Current.source = FeatureFlagChange::SOURCE_ADMIN
        FeatureFlags::Current.admin_user = proc { current_admin_user }
      end

      private def set_locale
        I18n.locale = extract_locale || I18n.default_locale
      end

      private def extract_locale
        parsed_locale = params[:locale] || request.env["HTTP_ACCEPT_LANGUAGE"] || ""

        AcceptLanguage.parse(parsed_locale).match(*I18n.available_locales)
      end

      private def current_user
        @current_user ||= current_admin_user
      end
      helper_method :current_user

      def current_ability
        @current_ability ||= AdminAbility.new(current_user)
      end

      def feature_enabled?(feature)
        Flipper.enabled?(feature, current_user)
      end

      # Neither gated nor redacted. An admin already sees email, sign-in IPs and
      # sign-in counts, and `show_online_status` is a promise to co-members and
      # friends rather than to the people running the site.
      def online_status_for(user)
        return if user.blank?

        online_user_ids.include?(user.id)
      end

      def resource_message(resource, action, state)
        I18n.t(state, scope: "resources.messages.#{action}", resource: I18n.t(:"resources.#{resource}"))
      end

      private def not_found(message = I18n.t("messages.record_not_found.base"))
        render json: {code: "not_found", message:}, status: :not_found
      end
    end
  end
end
