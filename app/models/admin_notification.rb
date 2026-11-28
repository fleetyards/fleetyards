# frozen_string_literal: true

class AdminNotification < ApplicationRecord
  belongs_to :admin_user
  belongs_to :record, polymorphic: true, optional: true

  enum :notification_type, {
    paints_import: "paints_import",
    modules_import: "modules_import",
    loaner_sync: "loaner_sync",
    uex_prices_import: "uex_prices_import",
    uex_commodity_prices_import: "uex_commodity_prices_import",
    uex_component_prices_import: "uex_component_prices_import",
    uex_equipment_prices_import: "uex_equipment_prices_import",
    uex_trade_routes_sync: "uex_trade_routes_sync",
    new_supporter: "new_supporter",
    rsi_api_blocked: "rsi_api_blocked",
    rsi_api_unblocked: "rsi_api_unblocked",
    rsi_markup_changed: "rsi_markup_changed",
    weekly_stats: "weekly_stats",
    ship_matrix_import: "ship_matrix_import",
    sc_data_import: "sc_data_import",
    sc_data_unlisted_models: "sc_data_unlisted_models",
    unplaced_foci: "unplaced_foci",
    import_run: "import_run",
    oauth_application_review: "oauth_application_review",
    inventory_transfer_reports: "inventory_transfer_reports",
    feedback: "feedback"
  }

  enum :severity, {
    info: "info",
    warning: "warning",
    error: "error"
  }, prefix: true

  TYPES = {
    paints_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-paint-roller"
    },
    modules_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-microchip"
    },
    loaner_sync: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-rocket-launch"
    },
    uex_prices_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-tags"
    },
    uex_commodity_prices_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-boxes-stacked"
    },
    uex_component_prices_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-microchip"
    },
    uex_equipment_prices_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-shirt"
    },
    uex_trade_routes_sync: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-route"
    },
    new_supporter: {
      retention: 90.days,
      access: [:supporters],
      icon: "fa-duotone fa-hand-holding-heart"
    },
    rsi_api_blocked: {
      retention: 30.days,
      access: [:"rsi-api-status"],
      icon: "fa-duotone fa-plug-circle-xmark"
    },
    rsi_api_unblocked: {
      retention: 30.days,
      access: [:"rsi-api-status"],
      icon: "fa-duotone fa-plug-circle-check"
    },
    # One row per page and failed check: every sync that meets the changed page
    # reports it, and the count says how many users it is stopping.
    rsi_markup_changed: {
      retention: 30.days,
      access: [:"rsi-api-status"],
      icon: "fa-duotone fa-code-compare"
    },
    weekly_stats: {
      retention: 30.days,
      access: [:stats],
      icon: "fa-duotone fa-chart-line"
    },
    ship_matrix_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-list-tree"
    },
    sc_data_import: {
      retention: 30.days,
      access: [:models],
      icon: "fa-duotone fa-database"
    },
    # Ships the game files describe that we have no model for. Kept longer than
    # the import reports around it: an undecided entry is a to-do, not a status
    # line, and it stays true until somebody acts on it.
    sc_data_unlisted_models: {
      retention: 90.days,
      access: [:models],
      icon: "fa-duotone fa-rocket"
    },
    # A to-do like the unlisted ships: it stays true until a mapping lands.
    unplaced_foci: {
      retention: 90.days,
      access: [:models],
      icon: "fa-duotone fa-crosshairs"
    },
    # The status line every other import leaves behind, at info when it
    # finished and at error when it did not.
    oauth_application_review: {
      retention: 90.days,
      access: [:oauth_applications],
      icon: "fa-duotone fa-key"
    },
    import_run: {
      retention: 30.days,
      access: [:imports],
      icon: "fa-duotone fa-file-import"
    },
    # One row for the whole queue rather than one per report, for the reason
    # `oauth_application_review` already records: anyone can sign up, so a
    # per-record notification turns a spree into an inbox nobody reads.
    inventory_transfer_reports: {
      retention: 90.days,
      # Sits with `users` rather than carrying a privilege of its own: a
      # grantable privilege with no policy behind it would reveal a section
      # nobody can open. It gets one when the review page lands.
      access: [:users],
      icon: "fa-duotone fa-flag"
    },
    feedback: {
      retention: 90.days,
      access: [:feedback],
      icon: "fa-duotone fa-comment-lines"
    }
  }.freeze

  before_validation :set_expires_at, on: :create
  before_validation :set_last_occurred_at, on: :create

  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }
  scope :inbox, -> { where(archived_at: nil) }
  scope :archived, -> { where.not(archived_at: nil) }
  scope :expired, -> { where(expires_at: ...Time.current) }
  scope :active, -> { where(expires_at: Time.current..) }

  DEFAULT_SORTING_PARAMS = "created_at desc"
  ALLOWED_SORTING_PARAMS = ["createdAt asc", "createdAt desc"].freeze

  paginates_per 24

  ransack_alias :search, :title_or_body

  # Sortable rather than filterable: the inbox keeps what has not been dealt
  # with on top, whichever way the client sorts underneath.
  ransacker :unread, type: :boolean do
    Arel.sql("admin_notifications.read_at IS NULL")
  end

  def self.ransackable_attributes(_auth_object = nil)
    %w[id notification_type severity read_at archived_at created_at title body search unread]
  end

  def self.ransackable_associations(_auth_object = nil)
    []
  end

  def self.type_config(type)
    TYPES.fetch(type.to_sym)
  end

  def self.retention_for(type)
    type_config(type)[:retention]
  end

  def self.access_for(type)
    type_config(type)[:access]
  end

  def self.icon_for(type)
    type_config(type)[:icon]
  end

  def self.recipients_for(type)
    access = access_for(type)

    AdminUser.all.select { |admin_user| admin_user.has_access?(access) }
  end

  def self.types_for(admin_user)
    TYPES.select { |_type, config| admin_user.has_access?(config[:access]) }.keys.map(&:to_s)
  end

  # A dedupe_key folds repeat reports of the same content into the row that is
  # still unread, so a weekly job that keeps finding nothing does not stack up.
  # A repeat replaces the body, unless the body is a callable: that one is
  # handed the unread row's body (nil for a new row) and builds on it.
  def self.notify!(type:, title:, body: nil, severity: :info, link: nil, icon: nil, record: nil, dedupe_key: nil)
    recipients_for(type).map do |admin_user|
      notification = upsert_for(
        admin_user:, type:, title:, body:, severity:, link:,
        icon: icon || icon_for(type), record:, dedupe_key:
      )

      broadcast(notification)

      notification
    end
  end

  def self.upsert_for(admin_user:, type:, title:, body:, severity:, link:, icon:, record:, dedupe_key:)
    retried = false

    begin
      # Matching the partial unique index: an archived notification has been
      # dealt with, so a repeat report starts a new row in the inbox.
      existing = dedupe_key.presence && inbox.unread.find_by(
        admin_user:, notification_type: type, dedupe_key:
      )

      if existing
        # Reloaded under the lock: two reports counting from the same read
        # would record one. A row read or archived since the lookup has been
        # dealt with, so the report starts a new one instead.
        folded = existing.with_lock do
          next false if existing.read_at || existing.archived_at

          existing.update!(
            title:, severity:, link:, icon:, record:,
            body: resolve_body(body, existing.body),
            occurrences: existing.occurrences + 1,
            last_occurred_at: Time.current,
            expires_at: Time.current + retention_for(type)
          )
        end

        return existing if folded
      end

      # A concurrent report can insert the same dedupe key between the lookup
      # and the insert; the partial unique index turns that into a conflict we
      # replay into the update branch above. The savepoint keeps a surrounding
      # transaction usable after the failed insert.
      transaction(requires_new: true) do
        create!(
          admin_user:, notification_type: type, title:,
          body: resolve_body(body, nil), severity:,
          link:, icon:, record:, dedupe_key:
        )
      end
    rescue ActiveRecord::RecordNotUnique
      raise if retried

      retried = true
      retry
    end
  end
  private_class_method :upsert_for

  # For a report whose subject changed without anything new happening: the
  # row is corrected in place, with no toast and no extra occurrence. Read rows
  # are included, since they still sit in the inbox stating the old figure.
  #
  # `as_of` is when the caller looked at the subject: a row reported after that
  # carries newer news than the correction and is left alone.
  def self.revise!(type:, dedupe_key:, as_of:, title:, body: nil, record: nil)
    settleable(type:, dedupe_key:, as_of:).find_each do |notification|
      notification.update!(title:, body:, record:)
    end
  end

  # For a report that no longer holds, such as a queue that has emptied.
  def self.withdraw!(type:, dedupe_key:, as_of:)
    settleable(type:, dedupe_key:, as_of:).group_by(&:admin_user).each do |admin_user, notifications|
      notifications.each(&:archive!)

      broadcast_settled(admin_user, notifications.map(&:id))
    end
  end

  def self.settleable(type:, dedupe_key:, as_of:)
    inbox.where(notification_type: type, dedupe_key:, last_occurred_at: ..as_of)
  end
  private_class_method :settleable

  def self.resolve_body(body, earlier_body)
    body.respond_to?(:call) ? body.call(earlier_body) : body
  end
  private_class_method :resolve_body

  def self.broadcast(notification)
    AdminNotificationsChannel.broadcast_to(notification.admin_user, notification.to_jbuilder_hash)
  rescue => e
    Rails.logger.error("Admin notification delivery failed for #{notification.id}: #{e.message}")
  end
  private_class_method :broadcast

  # A toast is shown in every tab the admin has open, while reading, archiving
  # or deleting happens in one of them - so the others hear it from here.
  def self.broadcast_settled(admin_user, ids)
    return if ids.empty?

    AdminNotificationsChannel.broadcast_to(admin_user, {settledIds: ids})
  rescue => e
    Rails.logger.error("Admin notification settle delivery failed for #{admin_user.id}: #{e.message}")
  end

  # The default derives "api/v1/admin_notifications/admin_notification"; the
  # admin API namespaces its views one level deeper and drops the prefix.
  def jbuilder_template_path
    "admin/api/v1/notifications/notification"
  end

  def jbuilder_template_instance_name
    :notification
  end

  def read?
    read_at.present?
  end

  def archived?
    archived_at.present?
  end

  def mark_as_read!
    update!(read_at: Time.current)
  end

  def mark_as_unread!
    without_dedupe_conflict { update!(read_at: nil) }
  end

  def archive!
    update!(archived_at: Time.current)
  end

  def unarchive!
    without_dedupe_conflict { update!(archived_at: nil) }
  end

  # The dedupe index only covers what is unread and still in the inbox, so
  # moving a notification back into that set can collide with the row that
  # absorbed the repeats in the meantime. This one gives up its claim on the key
  # rather than the move failing - it is the older report of the two.
  private def without_dedupe_conflict
    yield
  rescue ActiveRecord::RecordNotUnique
    raise if dedupe_key.nil?

    self.dedupe_key = nil

    yield
  end

  private def set_expires_at
    self.expires_at ||= Time.current + self.class.retention_for(notification_type)
  end

  private def set_last_occurred_at
    self.last_occurred_at ||= Time.current
  end
end
