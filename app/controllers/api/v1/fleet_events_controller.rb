# frozen_string_literal: true

require "discord/scheduled_event_sync"

module Api
  module V1
    class FleetEventsController < ::Api::BaseController
      include SquadronVisibilityConcern
      include FleetEventScoped

      include FleetSubscriptionConcern

      after_action -> { pagination_header(:fleet_events) }, only: %i[index]

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:read" },
        unless: :user_signed_in?,
        only: %i[index show ics]
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?,
        only: %i[create update destroy unarchive sync_to_discord publish lock_signups unlock_signups start complete cancel skip_occurrence unskip_occurrence end_series split_series update_occurrence]

      before_action :set_fleet
      before_action :check_fleet_mission_builder_feature
      before_action -> { require_fleet_subscription(:events) }
      before_action :set_event, only: %i[show update destroy unarchive sync_to_discord publish lock_signups unlock_signups start complete cancel ics skip_occurrence unskip_occurrence end_series split_series update_occurrence]
      # Ahead of set_mission, whose 404 for a draft would otherwise tell a member
      # who may not create events which missions are published, and ahead of
      # from_mission!, which commits the event and its copied teams in one go.
      before_action -> { authorize! with: FleetEventPolicy, context: {fleet: @fleet}, to: :create? }, only: %i[create]
      before_action :set_mission, only: %i[create]

      def index
        authorize! with: FleetEventPolicy, context: {fleet: @fleet}

        scope = if params[:archived] == "true"
          @fleet.fleet_events.where.not(archived_at: nil)
        else
          @fleet.fleet_events.where(archived_at: nil)
        end
        scope = (params[:upcoming] == "true") ? scope.upcoming : scope
        scope = scope.past if params[:past] == "true"
        scope = reachable_fleet_events(scope)

        query_params = params.fetch(:q, {}).permit(:title_cont, :status_eq, :category_eq, :s)
        normalize_sort_params(query_params)

        # Only when one was asked for. `upcoming` and `past` order themselves,
        # and a default applied here would sit on top of their ordering for
        # every request that never mentioned sorting.
        if query_params["sorts"].present?
          query_params["sorts"] = sorting_params(FleetEvent, query_params["sorts"])
        end

        @q = scope.ransack(query_params)
        result = @q.result(distinct: true)

        @fleet_events = result_with_pagination(result, 30)
      end

      def show
        authorize! @fleet_event

        @viewer_event_role = compute_viewer_event_role(@fleet_event)
        @occurrence_date = parsed_show_occurrence_date
        @occurrence_state =
          if @occurrence_date
            @fleet_event.occurrence_state_for(@occurrence_date)
          end
      end

      private def parsed_show_occurrence_date
        raw = params[:occurrence_date].presence || params[:occurrence].presence
        return nil if raw.blank?
        Date.parse(raw.to_s)
      rescue ArgumentError, TypeError
        nil
      end

      def create
        @fleet_event = if @mission
          FleetEvent.from_mission!(@mission, event_params.merge(created_by: current_resource_owner))
        else
          @fleet.fleet_events.new(event_params.merge(created_by: current_resource_owner))
        end

        if @mission || @fleet_event.save
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_events.create", errors: @fleet_event.errors), status: :bad_request
        end
      rescue ActiveRecord::RecordInvalid => e
        render json: ValidationError.new("fleet_events.create", errors: e.record.errors), status: :bad_request
      end

      def update
        authorize! @fleet_event

        if @fleet_event.update(event_params)
          # At most one of them: each announces the event, and a save changing
          # both the audience and the date would otherwise announce it twice.
          change = audience_change || ("rescheduled" if @fleet_event.announcement_due_after_reschedule?)
          ActiveSupport::Notifications.instrument("fleet_event.#{change}", event: @fleet_event) if change

          render :show
        else
          render json: ValidationError.new("fleet_events.update", errors: @fleet_event.errors), status: :bad_request
        end
      end

      def destroy
        authorize! @fleet_event

        # Nothing was ever announced and nobody can have signed up, so a draft
        # goes rather than being archived -- abandoning a create leaves no trace.
        if @fleet_event.archived? || @fleet_event.draft?
          if @fleet_event.destroy
            ActiveSupport::Notifications.instrument("fleet_event.destroyed", event: @fleet_event)
          else
            render json: ValidationError.new("fleet_events.destroy", errors: @fleet_event.errors), status: :bad_request
          end
        elsif @fleet_event.archive!
          ActiveSupport::Notifications.instrument("fleet_event.archived", event: @fleet_event)
          render :show
        else
          render json: ValidationError.new("fleet_events.destroy", errors: @fleet_event.errors), status: :bad_request
        end
      end

      def skip_occurrence
        authorize! @fleet_event, to: :update?

        unless @fleet_event.recurring?
          render json: {code: "not_recurring", message: "Event is not recurring"}, status: :unprocessable_entity
          return
        end

        date = params[:date].presence || params.dig(:occurrence_date)
        if date.blank?
          render json: {code: "missing_date", message: "date is required"}, status: :bad_request
          return
        end

        parsed = Date.parse(date.to_s)
        @fleet_event.skip_occurrence!(parsed)

        # If this occurrence was previously pushed to Discord, drop the
        # scheduled event there so members don't see an orphan.
        state = @fleet_event.occurrence_state_for(parsed)
        if state&.discord_event_id.present?
          begin
            ::Discord::ScheduledEventSync.new(@fleet_event, occurrence_date: parsed).delete!
          rescue ::Discord::ApiClient::Error => e
            Rails.logger.warn("[discord-sync] could not clean up scheduled event after skip: #{e.message}")
          end
        end

        render :show
      end

      def unskip_occurrence
        authorize! @fleet_event, to: :update?

        unless @fleet_event.recurring?
          render json: {code: "not_recurring", message: "Event is not recurring"}, status: :unprocessable_entity
          return
        end

        date = params[:date].presence
        if date.blank?
          render json: {code: "missing_date", message: "date is required"}, status: :bad_request
          return
        end

        @fleet_event.unskip_occurrence!(Date.parse(date.to_s))

        render :show
      end

      # Update an individual occurrence of a recurring event. Override
      # columns on the per-occurrence state row (title, description,
      # location, etc) leave the parent event unchanged. Pass nil to clear
      # a previously-set override and fall back to the event's value.
      def update_occurrence
        authorize! @fleet_event, to: :update?

        unless @fleet_event.recurring?
          render json: {code: "not_recurring", message: "Event is not recurring"}, status: :unprocessable_entity
          return
        end

        date = params[:date].presence
        if date.blank?
          render json: {code: "missing_date", message: "date is required"}, status: :bad_request
          return
        end

        parsed = Date.parse(date.to_s)
        state = @fleet_event.occurrence_state_for(parsed, build: true)

        attrs = params.permit(
          :title, :description, :briefing,
          :location, :meetup_location, :location_id, :meetup_location_id, :scenario, :cover_image_preset
        ).to_h
        state.assign_attributes(attrs)

        if state.save
          @occurrence_state = state
          render :occurrence_state
        else
          render json: ValidationError.new("fleet_events.update_occurrence", errors: state.errors), status: :bad_request
        end
      end

      def end_series
        authorize! @fleet_event, to: :update?

        unless @fleet_event.recurring?
          render json: {code: "not_recurring", message: "Event is not recurring"}, status: :unprocessable_entity
          return
        end

        date = params[:date].presence
        if date.blank?
          render json: {code: "missing_date", message: "date is required"}, status: :bad_request
          return
        end

        @fleet_event.end_series_at!(date)
        render :show
      end

      # Ends the series the day before `date` and continues it as a new event
      # from that occurrence on, carrying the later signups over. Editing the
      # returned event is how "this and following" is changed.
      def split_series
        authorize! @fleet_event, to: :update?

        date = params[:date].presence
        if date.blank?
          render json: {code: "missing_date", message: "date is required"}, status: :bad_request
          return
        end

        successor = ::FleetEvents::SeriesSplit.new(@fleet_event, date).call

        if successor.fleet_event_occurrence_states.where.not(discord_event_id: nil).exists?
          ::Discord::SyncFleetEventJob.perform_async(successor.id, "upsert_occurrences")
        end

        @fleet_event = successor
        @viewer_event_role = compute_viewer_event_role(successor)
        render :show, status: :created
      rescue ::FleetEvents::SeriesSplit::NotRecurring
        render json: {code: "not_recurring", message: "Event is not recurring"}, status: :unprocessable_entity
      rescue ::FleetEvents::SeriesSplit::NotAnOccurrence
        render json: {code: "not_an_occurrence", message: "The series has no occurrence on that date"}, status: :unprocessable_entity
      rescue ::FleetEvents::SeriesSplit::AtSeriesStart
        render json: {code: "split_at_series_start", message: "The series starts on that date; edit the series instead"}, status: :unprocessable_entity
      rescue Date::Error
        render json: {code: "invalid_date", message: "date is not a valid date"}, status: :bad_request
      rescue ActiveRecord::RecordInvalid => e
        render json: ValidationError.new("fleet_events.split_series", errors: e.record.errors), status: :bad_request
      end

      def unarchive
        authorize! @fleet_event, to: :unarchive?

        unless @fleet_event.archived?
          render json: {code: "invalid_state", message: "Event is not archived"}, status: :bad_request
          return
        end

        @fleet_event.unarchive!
        ActiveSupport::Notifications.instrument("fleet_event.unarchived", event: @fleet_event)
        render :show
      end

      def ics
        authorize! @fleet_event, to: :show?

        ics = Calendars::IcsBuilder.new([@fleet_event],
          calendar_name: @fleet_event.title,
          organizer_name: @fleet.name).to_ics
        send_data ics,
          type: "text/calendar; charset=utf-8",
          disposition: %(attachment; filename="#{@fleet_event.slug}.ics")
      end

      # Manually push the event to Discord. Useful for events that were
      # already published before the fleet connected its Discord server,
      # since publish-time notifications already fired and won't be replayed.
      DISCORD_SYNC_OCCURRENCE_COUNT = 4

      def sync_to_discord
        authorize! @fleet_event, to: :update?

        unless @fleet_event.discord_guild_wide?
          render json: {code: "discord_restricted_event", message: "An event held to squadrons or officers is announced in their channels, not as a scheduled event"}, status: :unprocessable_entity
          return
        end

        sync = ::Discord::ScheduledEventSync.new(@fleet_event)
        unless sync.runnable?
          render json: {code: "discord_not_configured", message: "Discord isn't configured for this fleet"}, status: :unprocessable_entity
          return
        end

        if @fleet_event.recurring?
          occurrences = @fleet_event
            .occurrences(from: Time.current, to: 16.weeks.from_now)
            .first(DISCORD_SYNC_OCCURRENCE_COUNT)

          occurrences.each do |occurrence|
            ::Discord::ScheduledEventSync.new(
              @fleet_event,
              occurrence_date: occurrence.to_date
            ).upsert!
          end
        else
          sync.upsert!
        end

        render :show
      rescue ::Discord::ApiClient::Error => e
        # A 403 is the server's permissions refusing the bot, which only the
        # fleet can fix -- trying again changes nothing.
        code = (e.status == 403) ? "discord_missing_permissions" : "discord_error"
        render json: {code:, message: e.message}, status: :bad_gateway
      end

      %i[publish lock_signups unlock_signups start complete].each do |action|
        define_method(action) do
          authorize! @fleet_event, to: :"#{action}?"
          if @fleet_event.send("may_#{action}?")
            @fleet_event.send("#{action}!")
            ActiveSupport::Notifications.instrument("fleet_event.#{transition_name(action)}", event: @fleet_event)
            render :show
          else
            render json: {code: "invalid_state", message: "Cannot #{action} from #{@fleet_event.status}"}, status: :bad_request
          end
        end
      end

      def cancel
        authorize! @fleet_event, to: :cancel?
        if @fleet_event.may_cancel?
          @fleet_event.update(cancelled_reason: params[:cancelled_reason]) if params[:cancelled_reason].present?
          @fleet_event.cancel!
          ActiveSupport::Notifications.instrument("fleet_event.cancelled", event: @fleet_event)
          render :show
        else
          render json: {code: "invalid_state", message: "Cannot cancel from #{@fleet_event.status}"}, status: :bad_request
        end
      end

      private def transition_name(action)
        case action
        when :publish then "published"
        when :lock_signups then "locked"
        when :unlock_signups then "unlocked"
        when :start then "started"
        when :complete then "completed"
        else action.to_s
        end
      end

      # The API accepts a null lock window but the column cannot hold one, so a
      # null leaves the stored window alone for when the lock is turned back on.
      private def event_params
        authorized(params, with: FleetEventPolicy, context: {fleet: @fleet}).tap do |permitted|
          permitted.delete(:auto_lock_minutes_before) if permitted[:auto_lock_minutes_before].nil?
        end
      end

      # Narrowed after the fact, so whatever announced it to the whole fleet
      # takes it back -- and opened up again, it puts it back.
      private def audience_change
        return unless @fleet_event.saved_change_to_visibility?
        return "restricted" unless @fleet_event.discord_guild_wide?
        return if @fleet_event.draft?
        return "unrestricted" unless guild_wide_visibility?(@fleet_event.visibility_before_last_save)

        "audience_changed" if ::Discord::EventAnnouncement.separate_public_channel?(@fleet)
      end

      # Whoever may run the fleet's events reaches all of them -- including the
      # squadron ones they are not in, which they may well have created.
      private def guild_wide_visibility?(visibility)
        FleetEvent.new(visibility: visibility).discord_guild_wide?
      end

      private def set_fleet
        @fleet = authorized_scope(Fleet.all).find_by!(slug: params[:fleet_slug])
        authorize! @fleet, to: :show?
      end

      private def set_event
        @fleet_event = @fleet.fleet_events.find_by!(slug: params[:slug])
      end

      private def set_mission
        return if params[:mission_slug].blank?

        # A draft has not been offered to the fleet yet and an archived one has
        # been withdrawn, so neither is a template.
        @mission = @fleet.missions.active.published.find_by!(slug: params[:mission_slug])
      end

      private def compute_viewer_event_role(event)
        viewer = current_resource_owner
        return nil unless viewer

        return "creator" if event.created_by_id == viewer.id
        event.event_admin_role_for(viewer)
      end

      private def check_fleet_mission_builder_feature
        return if feature_enabled?("fleet_mission_builder", @fleet)

        render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
      end
    end
  end
end
