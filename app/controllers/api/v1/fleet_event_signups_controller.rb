# frozen_string_literal: true

module Api
  module V1
    class FleetEventSignupsController < ::Api::BaseController
      include FleetSubscriptionConcern

      before_action :authenticate_user!, only: []
      before_action -> { doorkeeper_authorize! "fleet", "fleet:write" },
        unless: :user_signed_in?

      before_action :set_slot, only: %i[create update destroy_self]
      before_action :set_event_for_event_signup, only: %i[event_signup]
      before_action :set_membership_for_slot, only: %i[create update destroy_self]
      before_action :set_membership_for_event, only: %i[event_signup]
      before_action :set_signup_for_self, only: %i[update destroy_self]
      before_action :set_signup_admin, only: %i[destroy update_admin]
      before_action :check_fleet_mission_builder_feature
      before_action -> { require_fleet_subscription(:events) }

      def create
        if @membership.nil?
          render json: {code: "forbidden", message: "Not a fleet member"}, status: :forbidden
          return
        end

        own_invite = @slot.fleet_event_signups.find_by(fleet_membership_id: @membership.id, status: "invited")
        target_status = requested_status_for(@slot.fleet_event, @slot, params[:status], current: own_invite&.status)

        occurrence_date = parsed_occurrence_date(params[:occurrence_date])
        if @slot.fleet_event.recurring? && occurrence_date.blank?
          authorize! @slot.fleet_event, with: FleetEventPolicy, to: :show?
          render json: {code: "missing_occurrence_date", message: "occurrence_date is required for recurring events"}, status: :unprocessable_entity
          return
        end

        # If the member already has an unassigned (interested/tentative) signup
        # for this event/occurrence, promote it onto this slot rather than
        # creating a new one (which would fail unique-active-signup validation).
        # A team seat is held on top of a ship seat or a place in the pool, so
        # only another team seat stands in its way and the pool is left alone.
        existing = @slot.fleet_event.fleet_event_signups
          .where(fleet_membership_id: @membership.id, occurrence_date: occurrence_date)
          .where.not(status: "withdrawn")
          .same_kind_as(@slot)
          .order(Arel.sql("fleet_event_slot_id IS NULL"))
          .first

        if existing && existing.fleet_event_slot_id.present? && existing.fleet_event_slot_id != @slot.id
          authorize! existing, with: FleetEventSignupPolicy, context: {fleet_event: @slot.fleet_event}, to: :create?
          render json: {code: "already_signed_up", message: "Already signed up to a different slot"}, status: :conflict
          return
        end

        if existing
          @signup = existing
          attrs = {
            fleet_event_slot_id: @slot.id,
            status: target_status,
            notes: params[:notes].presence || @signup.notes
          }
          attrs[:vehicle_id] = params[:vehicle_id] if params.key?(:vehicle_id)

          authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @slot.fleet_event}, to: :update?

          previous_status = @signup.status
          if @signup.update_without_conflict(attrs)
            event_name = (previous_status != @signup.status) ? "fleet_event_signup.status_changed" : "fleet_event_signup.created"
            ActiveSupport::Notifications.instrument(event_name, signup: @signup, previous_status: previous_status)
            render :show
          else
            render json: ValidationError.new("fleet_event_signups.create", errors: @signup.errors), status: :bad_request
          end
          return
        end

        @signup = @slot.fleet_event_signups.new(
          fleet_event: @slot.fleet_event,
          fleet_membership_id: @membership.id,
          status: target_status,
          vehicle_id: params[:vehicle_id],
          notes: params[:notes],
          occurrence_date: occurrence_date
        )

        authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @slot.fleet_event}

        if @signup.save_without_conflict
          ActiveSupport::Notifications.instrument("fleet_event_signup.created", signup: @signup)
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_event_signups.create", errors: @signup.errors), status: :bad_request
        end
      end

      # Sign up to the event without picking a slot. Acts as upsert: if the
      # member already has an unassigned signup, updates it (so they can switch
      # interested ↔ tentative ↔ confirmed without withdrawing first). If they
      # are already in a slot, returns 409 — they need to withdraw first.
      def event_signup
        if @membership.nil?
          render json: {code: "forbidden", message: "Not a fleet member"}, status: :forbidden
          return
        end

        requested_status =
          params[:status].presence&.then { |s| FleetEventSignup::MEMBER_REQUESTABLE_STATUSES.include?(s) ? s : "interested" } ||
          "interested"

        occurrence_date = parsed_occurrence_date(params[:occurrence_date])
        if @event.recurring? && occurrence_date.blank?
          authorize! @event, with: FleetEventPolicy, to: :show?
          render json: {code: "missing_occurrence_date", message: "occurrence_date is required for recurring events"}, status: :unprocessable_entity
          return
        end

        existing = @event.fleet_event_signups
          .where(fleet_membership_id: @membership.id, occurrence_date: occurrence_date, team_seat: false)
          .where.not(status: "withdrawn")
          .first

        if existing && existing.fleet_event_slot_id.present?
          authorize! existing, with: FleetEventSignupPolicy, context: {fleet_event: @event}, to: :create?
          render json: {code: "already_signed_up", message: "Already signed up to a slot in this event"}, status: :conflict
          return
        end

        if existing
          @signup = existing
          authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @event}, to: :update?

          attrs = {status: requested_status}
          attrs[:notes] = params[:notes] if params.key?(:notes)
          attrs[:vehicle_id] = params[:vehicle_id] if params.key?(:vehicle_id)

          previous_status = @signup.status
          if @signup.update_without_conflict(attrs)
            if previous_status != @signup.status
              ActiveSupport::Notifications.instrument(
                "fleet_event_signup.status_changed",
                signup: @signup,
                previous_status: previous_status
              )
            end
            render :show
          else
            render json: ValidationError.new("fleet_event_signups.update", errors: @signup.errors), status: :bad_request
          end
          return
        end

        @signup = @event.fleet_event_signups.new(
          fleet_membership_id: @membership.id,
          fleet_event_slot_id: nil,
          status: requested_status,
          vehicle_id: params[:vehicle_id],
          notes: params[:notes],
          occurrence_date: occurrence_date
        )

        authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @event}, to: :create?

        if @signup.save_without_conflict
          ActiveSupport::Notifications.instrument("fleet_event_signup.created", signup: @signup)
          render :show, status: :created
        else
          render json: ValidationError.new("fleet_event_signups.create", errors: @signup.errors), status: :bad_request
        end
      end

      def update
        authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @slot.fleet_event}

        previous_status = @signup.status
        if @signup.update_without_conflict(self_signup_attrs)
          if previous_status != @signup.status
            ActiveSupport::Notifications.instrument("fleet_event_signup.status_changed", signup: @signup, previous_status: previous_status)
          end
          render :show
        else
          render json: ValidationError.new("fleet_event_signups.update", errors: @signup.errors), status: :bad_request
        end
      end

      # Admin endpoint — can reassign slot, change status (including approving
      # `pending` to `confirmed`), or update notes/vehicle.
      def update_admin
        authorize! @signup, with: FleetEventSignupPolicy,
          context: {fleet_event: @signup.fleet_event}, to: :manage?

        @signup = other_kind_signup || @signup

        if leaving_team_seat_beside_another?
          @signup.withdraw!
          render :show
          return
        end

        previous_status = @signup.status
        previous_slot_id = @signup.fleet_event_slot_id
        @signup.placed_by_officer = true
        if @signup.update_without_conflict(admin_signup_attrs)
          if previous_slot_id != @signup.fleet_event_slot_id
            ActiveSupport::Notifications.instrument(
              "fleet_event_signup.assigned",
              signup: @signup,
              previous_slot_id: previous_slot_id
            )
          end
          if previous_status != @signup.status
            ActiveSupport::Notifications.instrument(
              "fleet_event_signup.status_changed",
              signup: @signup,
              previous_status: previous_status,
              by_admin: true
            )
          end
          render :show
        else
          render json: ValidationError.new("fleet_event_signups.update", errors: @signup.errors), status: :bad_request
        end
      end

      def destroy_self
        authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @slot.fleet_event}, to: :destroy?

        @signup.withdraw!
        ActiveSupport::Notifications.instrument("fleet_event_signup.withdrawn", signup: @signup)
        head :no_content
      end

      def destroy
        authorize! @signup, with: FleetEventSignupPolicy, context: {fleet_event: @signup.fleet_event}, to: :destroy?

        @signup.withdraw!
        ActiveSupport::Notifications.instrument("fleet_event_signup.withdrawn", signup: @signup, kicked: true)
        head :no_content
      end

      # Member-side update params — never allow direct status promotion past
      # what their slot's approval mode allows.
      private def self_signup_attrs
        attrs = params.permit(:status, :vehicle_id, :notes).to_h.symbolize_keys
        if attrs[:status].present?
          attrs[:status] = requested_status_for(@signup.fleet_event, @signup.fleet_event_slot, attrs[:status], current: @signup.status)
        end
        attrs
      end

      # A team seat, like the lead's, is held beside a ship seat or a place in
      # the pool. A seated signup sent to a slot of the other kind keeps its
      # seat: the member's signup of that kind is the one that moves, or a new
      # one is made when they have none.
      private def other_kind_signup
        slot_id = params[:fleet_event_slot_id]
        return if slot_id.blank? || @signup.fleet_event_slot_id.blank?

        slot = FleetEventSlot.find_by(id: slot_id)
        return if slot.nil? || FleetEventSignup.team_seat_slot?(slot) == @signup.team_seat

        scope = @signup.fleet_event.fleet_event_signups
          .where(fleet_membership_id: @signup.fleet_membership_id, occurrence_date: @signup.occurrence_date)

        scope.where.not(status: "withdrawn").same_kind_as(slot).first ||
          scope.new(vehicle_id: (@signup.vehicle_id unless FleetEventSignup.team_seat_slot?(slot)))
      end

      # Taken out of a team seat, a member who also holds a ship seat or waits
      # in the pool keeps that; the team seat's signup is done, not a second
      # one for the pool.
      private def leaving_team_seat_beside_another?
        return false unless params.key?(:fleet_event_slot_id) && params[:fleet_event_slot_id].blank?
        return false unless @signup.team_seat && @signup.fleet_event_slot_id.present?

        @signup.fleet_event.fleet_event_signups
          .where(fleet_membership_id: @signup.fleet_membership_id, occurrence_date: @signup.occurrence_date, team_seat: false)
          .where.not(status: "withdrawn")
          .exists?
      end

      private def admin_signup_attrs
        attrs = params.permit(:status, :vehicle_id, :notes, :fleet_event_slot_id).to_h.symbolize_keys
        # Slot-bound signups must be confirmed (or pending awaiting approval).
        # If an admin assigns a slot but doesn't override status, promote any
        # tentative/interested status to confirmed automatically.
        if attrs.key?(:fleet_event_slot_id) && attrs[:fleet_event_slot_id].present?
          current_status = attrs[:status].presence || @signup.status
          unless FleetEventSignup::SLOT_BOUND_STATUSES.include?(current_status)
            attrs[:status] = "confirmed"
          end
        end
        attrs
      end

      private def requested_status_for(event, slot, requested, current: nil)
        requested = requested.presence || "confirmed"
        unless FleetEventSignup::MEMBER_REQUESTABLE_STATUSES.include?(requested)
          requested = "confirmed"
        end

        # Tentative/interested are event-level only — picking a slot is a
        # commitment, so coerce to confirmed.
        requested = "confirmed" if slot.present? && requested != "confirmed"

        # Whoever built the flight already chose this member for the slot, so
        # accepting the invitation needs nobody's approval.
        return "confirmed" if current == "invited" && slot.present?

        approval = slot&.signup_approval.presence || event&.signup_approval || "direct"
        if approval == "confirmation_required" && requested == "confirmed"
          "pending"
        else
          requested
        end
      end

      private def set_slot
        @slot = FleetEventSlot.find(params[:id])
      end

      private def set_event_for_event_signup
        @fleet = Fleet.kept.find_by!(slug: params[:fleet_slug])
        @event = @fleet.fleet_events.find_by!(slug: params[:slug])
      end

      private def set_membership_for_slot
        return if @slot.nil?

        @membership = current_resource_owner&.fleet_memberships&.kept&.find_by(
          fleet_id: @slot.fleet_event.fleet_id,
          aasm_state: "accepted"
        )
      end

      private def set_membership_for_event
        return if @event.nil?

        @membership = current_resource_owner&.fleet_memberships&.kept&.find_by(
          fleet_id: @event.fleet_id,
          aasm_state: "accepted"
        )
      end

      private def set_signup_for_self
        return if @membership.nil?

        @signup = @slot.fleet_event_signups
          .where(fleet_membership_id: @membership.id)
          .where.not(status: "withdrawn")
          .first

        if @signup.nil?
          render json: {code: "not_found", message: "Signup not found"}, status: :not_found
          nil
        end
      end

      private def set_signup_admin
        @signup = FleetEventSignup.find(params[:id])
      end

      # Mirrors the capability check below: most actions never load a fleet,
      # only the slot or the signup the request is about.
      private def subscription_fleet
        @fleet || @slot&.fleet_event&.fleet || @signup&.fleet_event&.fleet
      end

      private def check_fleet_mission_builder_feature
        # Reached four ways — via a slot, an event, or a signup — so the actor
        # comes off whichever record this action loaded.
        fleet = @fleet || @slot&.fleet_event&.fleet || @signup&.fleet_event&.fleet
        return if feature_enabled?("fleet_mission_builder", fleet)

        render json: {code: "forbidden", message: "This feature is not available"}, status: :forbidden
      end

      private def parsed_occurrence_date(value)
        return nil if value.blank?
        Date.parse(value.to_s)
      rescue ArgumentError, TypeError
        nil
      end
    end
  end
end
