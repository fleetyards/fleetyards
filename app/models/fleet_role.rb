require "lexorank/rankable"

class FleetRole < ApplicationRecord
  include ResourceAccessConcern

  has_paper_trail on: ::VersionedItem::RECORDED_EVENTS

  belongs_to :fleet, touch: true
  has_many :fleet_memberships,
    dependent: :nullify
  has_many :restricted_handbook_pages, class_name: "FleetHandbookPage", foreign_key: :min_fleet_role_id,
    inverse_of: :min_fleet_role, dependent: nil

  rank!(group_by: :fleet)

  AVAILABLE_PRIVILEGES = [
    "fleet:roles:read",
    "fleet:roles:create",
    "fleet:roles:update",
    "fleet:roles:delete",
    "fleet:roles:manage"
  ].freeze

  PRIVILEGE_GROUPS = {
    "fleet" => Fleet::AVAILABLE_PRIVILEGES,
    "memberships" => FleetMembership::AVAILABLE_PRIVILEGES,
    "squadrons" => FleetSquadron::AVAILABLE_PRIVILEGES,
    "invites" => FleetInviteUrl::AVAILABLE_PRIVILEGES,
    "vehicles" => FleetVehicle::AVAILABLE_PRIVILEGES,
    # Read and nothing else: the markers belong to the members, so there is
    # nothing here for a fleet to create, update or delete. The roles page
    # omits a group's manage toggle when the group has none.
    "blueprints" => UserBlueprint::AVAILABLE_PRIVILEGES,
    "roles" => FleetRole::AVAILABLE_PRIVILEGES,
    "inventories" => FleetInventory::AVAILABLE_PRIVILEGES,
    "shopping_lists" => FleetShoppingList::AVAILABLE_PRIVILEGES,
    "allies" => FleetAlliance::AVAILABLE_PRIVILEGES,
    "contracts" => FleetContract::AVAILABLE_PRIVILEGES,
    "missions" => Mission::AVAILABLE_PRIVILEGES,
    "events" => FleetEvent::AVAILABLE_PRIVILEGES,
    "payouts" => PayoutLedger::AVAILABLE_PRIVILEGES,
    "notifications" => FleetNotificationSetting::AVAILABLE_PRIVILEGES,
    "announcements" => FleetAnnouncement::AVAILABLE_PRIVILEGES,
    "task_forces" => FleetTaskForce::AVAILABLE_PRIVILEGES,
    "awards" => FleetAward::AVAILABLE_PRIVILEGES,
    "handbook" => FleetHandbookPage::AVAILABLE_PRIVILEGES
  }.freeze

  # Reached through FleetMembership: the fleet's `role` filter by slug, the
  # admin list's by name.
  def self.ransackable_attributes(_auth_object = nil)
    %w[slug name]
  end

  def self.privilege_groups
    PRIVILEGE_GROUPS.map do |key, privileges|
      {
        key: key,
        privileges: privileges,
        manage_privilege: privileges.find { |privilege| privilege.end_with?(":manage") }
      }
    end
  end

  def self.all_available_privileges
    PRIVILEGE_GROUPS.values.flatten.uniq
  end

  validates :name, uniqueness: {case_sensitive: false, scope: :fleet}, presence: true
  validate :resource_access_changed
  validates :resource_access, inclusion: {in: all_available_privileges}
  validate :permanent_role_is_never_the_default
  validate :default_is_handed_over_not_dropped

  attr_accessor :handing_over_default

  # Set once: promote/demote and the members filter key on the slug, so a
  # renamed role keeps the one it was created with.
  before_create :update_slugs
  before_create :setup_rank
  before_destroy :check_if_can_be_destroyed, prepend: true

  # Interpolated into a Discord API path, like the ids on the fleet's settings.
  normalizes :discord_role_id, with: ->(value) { value.strip.presence }
  validates :discord_role_id, format: {with: ::Discord::ApiClient::SNOWFLAKE_FORMAT, message: :not_a_discord_id}, allow_nil: true
  # @everyone has the guild's own id. Discord refuses to add or remove it, so
  # every sync of the rank would fail.
  validate do
    errors.add(:discord_role_id, :everyone_role) if discord_role_id.present? && discord_role_id == fleet&.fleet_notification_setting&.discord_guild_id
  end

  # Narrowed to this rank: a single mapping cannot affect anyone else.
  after_commit :backfill_discord_member_roles, if: :saved_change_to_discord_role_id?

  DEFAULT_PRIVILEGES = {
    admin: [],
    officer: ["fleet:roles:manage"],
    member: ["fleet:roles:read"]
  }.freeze

  def self.preset_privileges
    {
      admin: [
        Fleet::DEFAULT_PRIVILEGES[:admin],
        FleetMembership::DEFAULT_PRIVILEGES[:admin],
        FleetSquadron::DEFAULT_PRIVILEGES[:admin],
        FleetInviteUrl::DEFAULT_PRIVILEGES[:admin],
        FleetVehicle::DEFAULT_PRIVILEGES[:admin],
        UserBlueprint::DEFAULT_PRIVILEGES[:admin],
        FleetRole::DEFAULT_PRIVILEGES[:admin],
        FleetInventory::DEFAULT_PRIVILEGES[:admin],
        FleetShoppingList::DEFAULT_PRIVILEGES[:admin],
        FleetAlliance::DEFAULT_PRIVILEGES[:admin],
        FleetContract::DEFAULT_PRIVILEGES[:admin],
        Mission::DEFAULT_PRIVILEGES[:admin],
        FleetEvent::DEFAULT_PRIVILEGES[:admin],
        PayoutLedger::DEFAULT_PRIVILEGES[:admin],
        FleetAnnouncement::DEFAULT_PRIVILEGES[:admin],
        FleetTaskForce::DEFAULT_PRIVILEGES[:admin],
        FleetAward::DEFAULT_PRIVILEGES[:admin],
        FleetHandbookPage::DEFAULT_PRIVILEGES[:admin]
      ].flatten.uniq,
      officer: [
        Fleet::DEFAULT_PRIVILEGES[:officer],
        FleetMembership::DEFAULT_PRIVILEGES[:officer],
        FleetSquadron::DEFAULT_PRIVILEGES[:officer],
        FleetInviteUrl::DEFAULT_PRIVILEGES[:officer],
        FleetVehicle::DEFAULT_PRIVILEGES[:officer],
        UserBlueprint::DEFAULT_PRIVILEGES[:officer],
        FleetRole::DEFAULT_PRIVILEGES[:officer],
        FleetInventory::DEFAULT_PRIVILEGES[:officer],
        FleetShoppingList::DEFAULT_PRIVILEGES[:officer],
        FleetAlliance::DEFAULT_PRIVILEGES[:officer],
        FleetContract::DEFAULT_PRIVILEGES[:officer],
        Mission::DEFAULT_PRIVILEGES[:officer],
        FleetEvent::DEFAULT_PRIVILEGES[:officer],
        PayoutLedger::DEFAULT_PRIVILEGES[:officer],
        FleetAnnouncement::DEFAULT_PRIVILEGES[:officer],
        FleetTaskForce::DEFAULT_PRIVILEGES[:officer],
        FleetAward::DEFAULT_PRIVILEGES[:officer],
        FleetHandbookPage::DEFAULT_PRIVILEGES[:officer]
      ].flatten.uniq,
      member: [
        Fleet::DEFAULT_PRIVILEGES[:member],
        FleetMembership::DEFAULT_PRIVILEGES[:member],
        FleetSquadron::DEFAULT_PRIVILEGES[:member],
        FleetInviteUrl::DEFAULT_PRIVILEGES[:member],
        FleetVehicle::DEFAULT_PRIVILEGES[:member],
        UserBlueprint::DEFAULT_PRIVILEGES[:member],
        FleetRole::DEFAULT_PRIVILEGES[:member],
        FleetInventory::DEFAULT_PRIVILEGES[:member],
        FleetShoppingList::DEFAULT_PRIVILEGES[:member],
        FleetAlliance::DEFAULT_PRIVILEGES[:member],
        FleetContract::DEFAULT_PRIVILEGES[:member],
        Mission::DEFAULT_PRIVILEGES[:member],
        FleetEvent::DEFAULT_PRIVILEGES[:member],
        PayoutLedger::DEFAULT_PRIVILEGES[:member],
        FleetAnnouncement::DEFAULT_PRIVILEGES[:member],
        FleetTaskForce::DEFAULT_PRIVILEGES[:member],
        FleetAward::DEFAULT_PRIVILEGES[:member],
        FleetHandbookPage::DEFAULT_PRIVILEGES[:member]
      ].flatten.uniq
    }
  end

  def self.setup_default_roles!(fleet)
    fleet.fleet_roles.find_or_create_by!(
      name: "Admin"
    ) do |role|
      role.resource_access = preset_privileges[:admin]
      role.rank = 0
      role.permanent = true
    end

    fleet.fleet_roles.find_or_create_by!(
      name: "Officer"
    ) do |role|
      role.resource_access = preset_privileges[:officer]
      role.rank = 10
    end

    fleet.fleet_roles.find_or_create_by!(
      name: "Member"
    ) do |role|
      role.resource_access = preset_privileges[:member]
      role.rank = 20
      role.new_member_default = fleet.fleet_roles.where(new_member_default: true).none?
    end
  end

  # There is always exactly one default, so it moves rather than being set and
  # cleared. The fleet lock serialises two moves, and the rows are read again
  # under it -- the default may have moved while this one waited.
  def make_default!
    transaction do
      Fleet.where(id: fleet_id).lock.take
      reload
      next if new_member_default?

      fleet.fleet_roles.where(new_member_default: true).where.not(id:).find_each do |previous|
        previous.handing_over_default = true
        previous.update!(new_member_default: false)
      end

      update!(new_member_default: true)
    end
  end

  private def setup_rank
    return if rank.present?

    index = fleet.fleet_roles.ranked.index(fleet.fleet_roles.ranked.last)

    return if index < 0

    move_to(index - 1)
  end

  # Nullifying would leave the members silently without any privileges, so a
  # role in use has to be emptied first. Skipped when the whole fleet is going
  # away -- Fleet destroys its roles before its memberships. Prepended because
  # the :nullify callback is registered first and would clear the rows we check.
  private def check_if_can_be_destroyed
    return if destroyed_by_association

    # Read from the row: the default may have moved since this record loaded.
    if FleetRole.where(id:, new_member_default: true).exists?
      errors.add(:base, I18n.t("activerecord.errors.models.fleet_role.attributes.base.cannot_destroy_default"))
      throw(:abort)
    end

    # Locked so a page being saved against this role either commits first and
    # is seen here, or waits and finds the role gone.
    lock!
    if restricted_handbook_pages.exists?
      errors.add(:base, :restricts_handbook_pages)
      throw(:abort)
    end

    return unless fleet_memberships.kept.exists?

    errors.add(:base, I18n.t("activerecord.errors.models.fleet_role.attributes.base.cannot_destroy_with_members"))
    throw(:abort)
  end

  # A new member must never be handed the whole fleet.
  private def permanent_role_is_never_the_default
    return unless new_member_default? && permanent?

    errors.add(:new_member_default, :permanent)
  end

  private def default_is_handed_over_not_dropped
    return unless persisted? && will_save_change_to_new_member_default?(from: true, to: false)
    return if handing_over_default

    errors.add(:new_member_default, :required)
  end

  private def resource_access_changed
    if resource_access_changed? && persisted? && permanent?
      errors.add(:resource_access, t("activerecord.errors.models.fleet_role.attributes.resource_access.changed"))
    end
  end

  private def update_slugs
    self.slug = generate_slug(name)
  end

  private def backfill_discord_member_roles
    previous_role_id, = saved_change_to_discord_role_id
    ::Discord::BackfillFleetMemberRolesJob.perform_async(fleet_id, id, [previous_role_id].compact)
  end
end
