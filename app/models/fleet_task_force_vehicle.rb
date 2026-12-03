# frozen_string_literal: true

# A ship stationed with a Task Force, or asked for by one. Only the owner puts
# a ship in: sanctioning their own ship stations it at once, while an officer's
# request waits until the owner accepts it. Declining or withdrawing is a plain
# delete.
class FleetTaskForceVehicle < ApplicationRecord
  STATUSES = %w[requested accepted].freeze

  # How ready a stationed ship is: ready for the next op, held in reserve as a
  # backup, or in drydock -- destroyed, or waiting on restock or repair.
  READINESS = %w[ready reserve drydock].freeze

  belongs_to :fleet_task_force, touch: true
  belongs_to :fleet
  belongs_to :vehicle
  belongs_to :requested_by, class_name: "FleetMembership", optional: true

  validates :status, inclusion: {in: STATUSES}
  validates :readiness, inclusion: {in: READINESS}
  validates :vehicle_id, uniqueness: {scope: :fleet_id, message: :already_stationed}

  validate :owner_is_in_the_fleet
  validate :vehicle_is_shared_with_the_fleet
  validate :vehicle_is_owned
  # Checked when a ship goes in: a hangar sync can mark it bundled later, and
  # the owner still has to be able to answer a request already made for it.
  validate :vehicle_stands_alone, on: :create

  before_validation :take_fleet_from_task_force
  before_save :stamp_acceptance

  after_create_commit :notify_owner, if: :requested?
  after_commit :sync_lineup, if: :lineup_affected?

  scope :accepted, -> { where(status: "accepted") }
  scope :requested, -> { where(status: "requested") }

  def requested?
    status == "requested"
  end

  def accepted?
    status == "accepted"
  end

  def owner
    vehicle&.user
  end

  def accept!
    update!(status: "accepted")

    notify_requester_accepted
  end

  private def lineup_affected?
    return accepted? if destroyed? || previously_new_record?

    saved_change_to_status?
  end

  # The Task Force may be gone already when its rows go with it.
  private def sync_lineup
    FleetTaskForce.find_by(id: fleet_task_force_id)&.sync_lineup!
  end

  private def take_fleet_from_task_force
    self.fleet_id = fleet_task_force&.fleet_id
  end

  private def stamp_acceptance
    self.accepted_at ||= Time.current if accepted?
  end

  private def owner_membership
    return if owner.blank? || fleet.blank?

    fleet.fleet_memberships.kept.accepted.find_by(user_id: owner.id)
  end

  private def owner_is_in_the_fleet
    return if vehicle.blank? || fleet.blank?

    errors.add(:vehicle, :not_in_fleet) if owner_membership.blank?
  end

  # Asking for a ship the fleet cannot see would tell the officer it exists.
  private def vehicle_is_shared_with_the_fleet
    return if vehicle.blank? || fleet.blank?
    return if FleetVehicle.exists?(fleet_id:, vehicle_id:)

    errors.add(:vehicle, :not_in_fleet)
  end

  # A ship on somebody's wishlist is not in a hangar to be stationed anywhere.
  private def vehicle_is_owned
    return if vehicle.blank?

    errors.add(:vehicle, :not_owned) if vehicle.wanted?
  end

  # A loaner or a snub that comes with a bigger ship goes wherever that ship
  # goes; stationing it apart would put one ship in two places.
  private def vehicle_stands_alone
    return if vehicle.blank?

    errors.add(:vehicle, :goes_with_parent) if vehicle.loaner? || vehicle.bundled?
  end

  private def notify_owner
    user = owner
    return if user.blank?

    I18n.with_locale(user.notification_locale) do
      Notification.notify!(
        user:,
        type: :fleet_task_force_ship_requested,
        title: I18n.t("notifications.fleet_task_force_ship_requested.title",
          username: requested_by&.user&.username, ship: ship_label, task_force: fleet_task_force.name),
        link: task_force_path,
        icon: "fa-duotone fa-flag-swallowtail",
        record: fleet_task_force
      )
    end
  end

  private def notify_requester_accepted
    user = requested_by&.user
    return if user.blank? || requested_by.discarded?

    I18n.with_locale(user.notification_locale) do
      Notification.notify!(
        user:,
        type: :fleet_task_force_ship_accepted,
        title: I18n.t("notifications.fleet_task_force_ship_accepted.title",
          username: owner&.username, ship: ship_label, task_force: fleet_task_force.name),
        link: task_force_path,
        icon: "fa-duotone fa-flag-swallowtail",
        record: fleet_task_force
      )
    end
  end

  # A name its owner keeps to themselves stays out of what others are told.
  private def ship_label
    (vehicle.name.presence if vehicle.name_visible?) || vehicle.model&.name
  end

  private def task_force_path
    "/fleets/#{fleet.slug}/task-forces/#{fleet_task_force.slug}/"
  end
end
