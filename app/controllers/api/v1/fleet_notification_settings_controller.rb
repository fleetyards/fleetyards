# frozen_string_literal: true

module Api
  module V1
    class FleetNotificationSettingsController < ::Api::BaseController
      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[show discord_status]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[update]

      before_action :set_fleet
      before_action :set_setting

      def show
        authorize! @setting, with: FleetNotificationSettingPolicy
      end

      # Probes Discord to confirm the fleet's guild binding is reachable with
      # the configured bot token. Returns a small status object the settings
      # page renders as a green/red pill.
      def discord_status
        authorize! @setting, with: FleetNotificationSettingPolicy, to: :show?

        render json: discord_status_payload.merge(installUrl: ::Discord::ApiClient.install_url)
      end

      private def discord_status_payload
        unless ::Discord::ApiClient.configured?
          return {ok: false, code: "missing_token", message: "Discord bot token is not configured server-side"}
        end

        if @setting.discord_guild_id.blank?
          return {ok: false, code: "missing_guild", message: "No Discord server linked to this fleet"}
        end

        begin
          guild = ::Discord::ApiClient.new.get_guild(@setting.discord_guild_id)
          {ok: true, guildId: guild["id"], guildName: guild["name"]}.merge(events_payload, roles_payload, posting_payload, join_role_payload, ping_payload)
        rescue ::Discord::ApiClient::Error => e
          code = case e.status
          when 401 then "invalid_token"
          when 403 then "bot_not_in_guild"
          when 404 then "guild_not_found"
          else "discord_error"
          end
          {ok: false, code: code, status: e.status, message: e.message}
        end
      end

      # Always reported for a linked server: pushing events there as scheduled
      # events is what linking one is for. An install from before Create Events
      # was requested keeps its old grant, and every sync then fails with a 403
      # that nothing else would explain.
      private def events_payload
        result = ::Discord::EventCapability.new(@setting.discord_guild_id).check(@setting.discord_channel_id)

        {eventsOk: result.ok?, eventsCode: result.code.to_s}
      end

      # Only reported once the fleet has asked for role management, so a fleet
      # that never mapped a role is not told to re-authorise for a feature it is
      # not using.
      #
      # A fleet that installed the bot before Manage Roles was requested keeps
      # its original grant -- Discord does not upgrade an existing install -- so
      # this is the only thing that tells them to re-authorise instead of the
      # sync failing quietly every time a member's rank changes.
      private def roles_payload
        managed = ([@setting.discord_member_role_id] +
          @setting.fleet.fleet_roles.pluck(:discord_role_id)).compact_blank.uniq

        return {} if managed.empty?

        result = ::Discord::RoleCapability.new(@setting.discord_guild_id).check(managed)

        {rolesOk: result.ok?, rolesCode: result.code.to_s}.tap do |payload|
          payload[:rolesDetail] = result.detail if result.detail.present?
        end
      end

      # Only reported once a role is set to be pinged: the fleet's defaults and
      # the ones its upcoming events picked for themselves.
      private def ping_payload
        wanted = ping_role_ids
        return {} if wanted.empty?

        result = ::Discord::PingCapability.new(@setting.discord_guild_id).check(wanted)

        {pingOk: result.ok?, pingCode: result.code.to_s}.tap do |payload|
          payload[:pingDetail] = result.detail if result.detail.present?
        end
      end

      private def ping_role_ids
        events = @fleet.fleet_events.active_status.starting_after(Time.current)

        [
          @setting.discord_publish_ping_role_id,
          @setting.discord_reminder_ping_role_id,
          *events.where(discord_publish_ping: "role").pluck(:discord_publish_ping_role_id),
          *events.where(discord_reminder_ping: "role").pluck(:discord_reminder_ping_role_id)
        ].compact_blank.uniq
      end

      # Only reported once a join role is picked. Listing a guild's members
      # needs the Server Members intent granted to the bot in Discord's
      # developer portal; without it the role is only seen when a player uses
      # an invite link, and the sweep that admits everyone holding it can
      # never run -- which nothing else would tell the fleet.
      private def join_role_payload
        return {} if @setting.discord_join_role_id.blank?

        ::Discord::ApiClient.new(timeout: ::Discord::GuildListing::ATTEMPT_TIMEOUT, retries: ::Discord::GuildListing::RETRIES)
          .list_guild_members(@setting.discord_guild_id, limit: 1)
        bot = ::Discord::BotStatus.current
        return {joinRoleOk: false, joinRoleCode: "bot_offline"} if bot.nil?
        return {joinRoleOk: false, joinRoleCode: "live_updates_off"} unless bot["members_intent"]

        {joinRoleOk: true}
      rescue ::Discord::ApiClient::Error => e
        (e.status == 403) ? {joinRoleOk: false, joinRoleCode: "members_intent_missing"} : {}
      rescue Faraday::Error
        {}
      end

      # Only reported once somewhere to post has been picked, for the same
      # reason as the roles. The detail names who is affected -- the fleet's own
      # channel or the squadrons -- because a channel id means nothing to
      # whoever reads the settings page.
      private def posting_payload
        owners = posting_channel_owners

        return {} if owners.empty?

        shared = shared_channel_owners
        if shared.any?
          return {postingOk: false, postingCode: "channel_shared", postingDetail: shared.join(", ")}
        end

        result = ::Discord::ChannelCapability.new(@setting.discord_guild_id).check(owners.keys, threads: @setting.discord_event_threads?)

        {postingOk: result.ok?, postingCode: result.code.to_s}.tap do |payload|
          affected = result.channel_ids.flat_map { |id| owners[id] }.uniq
          payload[:postingDetail] = affected.join(", ") if affected.any?
        end
      end

      # The restricted audiences whose channel another audience also reads:
      # the fleet's channels reach everybody, and the officers' channel is
      # kept from the squadrons as theirs is kept from the officers. Squadrons
      # sharing one channel among themselves are left alone.
      private def shared_channel_owners
        open_channels = [@setting.discord_announcement_channel_id, @setting.discord_public_channel_id].compact_blank
        officers = @setting.discord_officers_channel_id.presence
        squadrons = @fleet.fleet_squadrons.where.not(discord_channel_id: nil).order(:rank)
        officers_label = I18n.t("discord.channel_capability.officers")

        shared = []
        shared << officers_label if officers && open_channels.include?(officers)
        squadrons.each do |squadron|
          shared << squadron.name if [*open_channels, officers].compact.include?(squadron.discord_channel_id)
        end
        shared << officers_label if officers && squadrons.any? { |squadron| squadron.discord_channel_id == officers }

        shared.uniq
      end

      private def posting_channel_owners
        owners = Hash.new { |hash, key| hash[key] = [] }

        if @setting.discord_announcement_channel_id.present?
          owners[@setting.discord_announcement_channel_id] << I18n.t("discord.channel_capability.fleet")
        end

        if @setting.discord_public_channel_id.present?
          owners[@setting.discord_public_channel_id] << I18n.t("discord.channel_capability.public")
        end

        if @setting.discord_officers_channel_id.present?
          owners[@setting.discord_officers_channel_id] << I18n.t("discord.channel_capability.officers")
        end

        @fleet.fleet_squadrons.where.not(discord_channel_id: nil).order(:rank).each do |squadron|
          owners[squadron.discord_channel_id] << squadron.name
        end

        owners
      end

      def update
        authorize! @setting, with: FleetNotificationSettingPolicy
        authorize! @setting, with: FleetNotificationSettingPolicy, to: :update_join_role? if join_role_changing?

        @setting.assign_attributes(setting_params)

        # Holding a fleet privilege says nothing about a Discord server, so a
        # new link needs whoever makes it to run that server. Asked last, so a
        # malformed id is told so without a call to Discord.
        if @setting.discord_guild_id_changed? && @setting.discord_guild_id.present? && @setting.valid? &&
            !::Discord::GuildManagerCheck.new(guild_id: @setting.discord_guild_id, discord_uid: current_resource_owner.discord_uid).manager?
          @setting.errors.add(:discord_guild_id, :not_a_server_manager)
          render json: ValidationError.new("fleet_notification_settings.update", errors: @setting.errors), status: :bad_request
          return
        end

        if @setting.save
          render :show
        else
          render json: ValidationError.new("fleet_notification_settings.update", errors: @setting.errors), status: :bad_request
        end
      end

      # The settings form sends every field back, so only a different role
      # needs the invite privilege; resending the current one does not. Another
      # server clears the role, so changing it while one is set does too.
      private def join_role_changing?
        role_changing = params.key?(:discord_join_role_id) &&
          params[:discord_join_role_id].to_s.strip.presence != @setting.discord_join_role_id
        guild_changing = params.key?(:discord_guild_id) &&
          params[:discord_guild_id].to_s.strip.presence != @setting.discord_guild_id

        role_changing || (guild_changing && @setting.discord_join_role_id.present?)
      end

      private def setting_params
        permitted = params.permit(
          :discord_member_role_id,
          :discord_join_role_id,
          :discord_publish_ping_role_id,
          :discord_reminder_ping_role_id,
          :discord_event_threads,
          :discord_guild_id,
          :discord_channel_id,
          :discord_announcement_channel_id,
          :discord_public_channel_id,
          :discord_officers_channel_id,
          :discord_digest_weekday,
          :discord_digest_time,
          :discord_digest_timezone,
          :discord_webhook_url,
          enabled_in_app_events: []
        ).to_h.symbolize_keys

        # Front-end sends an empty string when the admin clears the webhook;
        # treat that as "remove the encrypted value".
        permitted[:discord_webhook_url] = nil if permitted[:discord_webhook_url] == ""
        permitted
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      # Concurrent requests for the same fleet both miss the association, so the
      # insert has to tolerate losing the race against the unique index.
      private def set_setting
        @setting = @fleet.fleet_notification_setting ||
          FleetNotificationSetting.create_or_find_by!(fleet: @fleet) do |setting|
            setting.enabled_in_app_events = FleetNotificationSetting::DEFAULT_IN_APP_EVENTS
          end
      end
    end
  end
end
