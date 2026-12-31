module Oauth
  class Application < ApplicationRecord
    include ::Doorkeeper::Orm::ActiveRecord::Mixins::Application
    include AASM

    paginates_per 24

    belongs_to :owner, polymorphic: true, optional: true
    belongs_to :reviewed_by, class_name: "AdminUser", optional: true

    encrypts :secret

    # Shown on the consent screen, so the person granting access can recognise
    # who is asking. `no_vector_image` is not optional on anything a user
    # uploads: an SVG can carry script, and this one is rendered to strangers.
    has_one_attached :logo
    validates :logo, no_vector_image: true

    # A refusal the owner cannot act on is worse than no answer at all, so the
    # reason is part of the transition rather than an optional note beside it.
    validates :rejection_reason, presence: true, if: :rejected?

    scope :pending_review, -> { where(aasm_state: "pending") }

    # The overlay ships this client ID, so it is fixed rather than generated.
    OVERLAY_UID = "M1uN7pWvW7FYuJ8itlU5scf7vX28nPbY8EDfIyJGC7g"
    OVERLAY_REDIRECT_URI = "http://127.0.0.1/callback"
    OVERLAY_SCOPES = "public profile:read hangar:read hangar:write game:write game:wallet game:contract game:live game:enemies game:beacons game:markers fleet:read"

    # Run from a data migration whenever the constants above change, so the
    # existing row follows the code.
    def self.ensure_overlay!
      application = find_or_initialize_by(uid: OVERLAY_UID)
      application.assign_attributes(
        name: "Fleetyards Overlay",
        confidential: false,
        redirect_uri: OVERLAY_REDIRECT_URI,
        scopes: OVERLAY_SCOPES
      )
      if application.new_record?
        application.aasm_state = "approved"
        application.approved_at = Time.current
      end
      application.syncing_first_party = true
      application.save!
      application
    ensure
      application&.syncing_first_party = false
    end

    DEFAULT_SORTING_PARAMS = "created_at desc"
    ADMIN_SORTING_PARAMS = [
      "name asc", "name desc", "aasmState asc", "aasmState desc",
      "authorizedUsersCount asc", "authorizedUsersCount desc",
      "createdAt asc", "createdAt desc", "updatedAt asc", "updatedAt desc"
    ]

    # People, not tokens: every refresh mints a new token, so a token count
    # grows with how long someone stays connected rather than with how many
    # connected.
    def self.authorized_users_count_sql
      <<~SQL.squish
        (SELECT COUNT(DISTINCT oauth_access_tokens.resource_owner_id) FROM oauth_access_tokens
          WHERE oauth_access_tokens.application_id = oauth_applications.id
            AND oauth_access_tokens.revoked_at IS NULL)
      SQL
    end

    def self.with_authorized_users_count
      select(arel_table[Arel.star], Arel.sql("#{authorized_users_count_sql} AS authorized_users_count"))
    end

    ransacker :authorized_users_count, type: :integer do
      Arel.sql(authorized_users_count_sql)
    end

    # Approval is granted for one redirect target and one set of scopes. Without
    # this, an application could be approved while harmless and then be pointed
    # somewhere else, carrying a review nobody performed. Model-level rather than
    # in the controller so no future write path can skip it. `ensure_overlay!`
    # alone is exempt: it writes constants reviewed in code, and sending the
    # overlay back to review would lock every user of it out.
    attr_accessor :syncing_first_party

    before_update :return_to_review,
      if: -> { approved? && !syncing_first_party && (redirect_uri_changed? || scopes_changed?) }

    after_create_commit :report_for_review, if: :pending?
    after_commit :sync_review_report, on: %i[update destroy],
      if: -> { destroyed? ? pending? : saved_change_to_aasm_state&.include?("pending") }

    # `whiny_transitions: false` matches the other state machines here, and
    # timestamps fill `approved_at` / `rejected_at`. Both events transition with
    # validation, so a reject without a reason fails rather than writing the
    # state and dropping the note.
    aasm timestamps: true, whiny_transitions: false do
      state :pending, initial: true
      state :approved
      state :rejected

      event :approve do
        transitions from: %i[pending rejected], to: :approved, after: :clear_rejection
      end

      event :reject do
        transitions from: %i[pending approved], to: :rejected
      end
    end

    # Deliberately not what ransack suggests, which includes `secret`. Only the
    # columns the admin list actually filters on: the list took `q` before this
    # existed, so any real filter raised.
    def self.ransackable_attributes(auth_object = nil)
      %w[aasm_state authorized_users_count created_at id name owner_id updated_at]
    end

    def self.policy_class
      OauthApplicationPolicy
    end

    def authorized_users_count
      return self[:authorized_users_count] if has_attribute?(:authorized_users_count)

      access_tokens.where(revoked_at: nil).distinct.count(:resource_owner_id)
    end

    # What `allow_grant_flow_for_client` asks. Kept as a predicate rather than a
    # bare state comparison because the initializer is the one place a wrong
    # answer hands a stranger a working client.
    def usable_as_client?
      approved?
    end

    def first_party?
      uid == OVERLAY_UID
    end

    # Fleetyards' own clients belong to no account.
    def validate_owner?
      !first_party? && super
    end

    private def clear_rejection
      self.rejection_reason = nil
      self.rejected_at = nil
    end

    private def return_to_review
      self.aasm_state = "pending"
      self.approved_at = nil
    end

    # The operator finds out from the notification center rather than by
    # happening to open the admin page.
    #
    # One row for the whole queue, not one per application: the dedupe key is
    # per recipient rather than per record, so the existing unread row is
    # rewritten with the new count. Keying it on the id instead would turn a
    # registration spree into an inbox nobody can read — and since anyone can
    # sign up, a per-user cap would not prevent that.
    private def report_for_review
      AdminNotification.notify!(
        type: :oauth_application_review,
        **review_report,
        severity: :info,
        link: "/oauth-applications/?aasmStateEq=pending",
        dedupe_key: "oauth_application_review"
      )
    end

    # A review that leaves the notification counting it sends the operator to
    # a filtered list that no longer holds the application.
    private def sync_review_report
      return report_for_review if pending? && !destroyed?

      as_of = Time.current
      report = review_report

      if report[:record]
        AdminNotification.revise!(
          type: :oauth_application_review, dedupe_key: "oauth_application_review", as_of:, **report
        )
      else
        AdminNotification.withdraw!(type: :oauth_application_review, dedupe_key: "oauth_application_review", as_of:)
      end
    end

    private def review_report
      waiting = self.class.pending_review.count
      latest = self.class.pending_review.includes(:owner).order(created_at: :desc).first

      {
        record: latest,
        title: "#{waiting} OAuth #{"application".pluralize(waiting)} awaiting review",
        body: latest&.owner.is_a?(User) ? "Most recent: #{latest.name}, registered by #{latest.owner.username}" : "Most recent: #{latest&.name}"
      }
    end
  end
end
