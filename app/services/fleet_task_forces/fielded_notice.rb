# frozen_string_literal: true

module FleetTaskForces
  # Tells each owner once that a Task Force has fielded their ship on an op.
  # Waits until the op is open, as invitations do, because telling somebody
  # about a draft would announce it; a ship stamped as told is never told
  # again, whether the op is reopened or the team rebuilt around it.
  class FieldedNotice
    def self.deliver!(event, except_user_id: nil)
      return unless announceable?(event)

      FleetEventShip.unscoped
        .joins(:fleet_event_team)
        .where(fleet_event_teams: {fleet_event_id: event.id})
        .where.not(fleet_event_teams: {source_task_force_id: nil})
        .where.not(vehicle_id: nil)
        .where(owner_notified_at: nil)
        .includes(vehicle: %i[user model], fleet_event_team: :source_task_force)
        .find_each { |ship| new(event, ship).deliver!(except_user_id:) }
    end

    def self.announceable?(event)
      event.present? &&
        FleetEvents::SlotInvites::INVITING_STATUSES.include?(event.status) &&
        (event.recurring? || event.starts_at.blank? || event.starts_at > Time.current)
    end

    def initialize(event, ship)
      @event = event
      @ship = ship
    end

    def deliver!(except_user_id: nil)
      claimed = FleetEventShip.unscoped.where(id: @ship.id, owner_notified_at: nil)
        .update_all(owner_notified_at: Time.current)
      return if claimed.zero?

      owner = @ship.vehicle.user
      return if owner.blank? || owner.id == except_user_id
      return unless @event.fleet.fleet_memberships.kept.accepted.exists?(user_id: owner.id)

      I18n.with_locale(owner.notification_locale) do
        Notification.notify!(
          user: owner,
          type: :fleet_task_force_ship_fielded,
          title: I18n.t("notifications.fleet_task_force_ship_fielded.title",
            ship: ship_label, event: @event.title, task_force: @ship.fleet_event_team.source_task_force&.name),
          body: (I18n.t("notifications.fleet_task_force_ship_fielded.attend") if @event.task_force_owners_attend?),
          link: "/fleets/#{@event.fleet.slug}/events/#{@event.slug}",
          icon: "fa-duotone fa-flag-swallowtail",
          record: @event
        )
      end
    end

    private def ship_label
      vehicle = @ship.vehicle
      vehicle.name.presence || vehicle.model&.name
    end
  end
end
