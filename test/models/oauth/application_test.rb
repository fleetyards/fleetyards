# frozen_string_literal: true

require "test_helper"

module Oauth
  class ApplicationTest < ActiveSupport::TestCase
    test "is pending until somebody approves it" do
      application = create(:oauth_application, :pending)

      assert_predicate application, :pending?
      assert_not application.usable_as_client?
    end

    test "approving makes it usable and stamps the time" do
      application = create(:oauth_application, :pending)

      application.approve

      assert application.save

      assert_predicate application, :approved?
      assert_not_nil application.approved_at
      assert application.usable_as_client?
    end

    test "rejecting without a reason is refused" do
      application = create(:oauth_application, :pending)

      application.reject

      assert_not application.save
      assert_includes application.errors.attribute_names, :rejection_reason
      assert_predicate application.reload, :pending?
    end

    test "rejecting with a reason records it" do
      application = create(:oauth_application, :pending)
      application.rejection_reason = "Redirect target is not under the stated domain"

      application.reject

      assert application.save

      assert_predicate application, :rejected?
      assert_not_nil application.rejected_at
      assert_not application.usable_as_client?
    end

    test "approving a rejected application clears the refusal" do
      application = create(:oauth_application, :rejected)

      application.approve

      assert application.save

      assert_predicate application, :approved?
      assert_nil application.rejection_reason
      assert_nil application.rejected_at
    end

    # Approval is granted for one redirect target and one set of scopes, so
    # moving either afterwards would carry a review nobody performed.
    test "changing the redirect target returns an approved application to review" do
      application = create(:oauth_application)

      application.update!(redirect_uri: "https://somewhere-else.example.com/callback")

      assert_predicate application.reload, :pending?
      assert_nil application.approved_at
      assert_not application.usable_as_client?
    end

    test "changing the scopes returns an approved application to review" do
      application = create(:oauth_application)

      application.update!(scopes: ["public", "hangar:write"])

      assert_predicate application.reload, :pending?
    end

    test "renaming an approved application leaves it approved" do
      application = create(:oauth_application)

      application.update!(name: "Renamed")

      assert_predicate application.reload, :approved?
    end

    test "a pending application reports itself for review" do
      admin_user = create(:admin_user, :super_admin)

      assert_difference -> { AdminNotification.where(admin_user:, notification_type: "oauth_application_review").count }, 1 do
        create(:oauth_application, :pending)
      end
    end

    test "the review notification opens the list filtered to pending applications" do
      admin_user = create(:admin_user, :super_admin)

      create(:oauth_application, :pending)

      notification = AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review")
      assert_equal "/oauth-applications/?aasmStateEq=pending", notification.link
    end

    test "approving the last pending application archives the review notification" do
      admin_user = create(:admin_user, :super_admin)
      application = create(:oauth_application, :pending)

      application.approve
      application.save!

      notification = AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review")
      assert_predicate notification, :archived?
    end

    test "rejecting one of several pending applications recounts the review notification" do
      admin_user = create(:admin_user, :super_admin)
      older = create(:oauth_application, :pending, name: "Older")
      newer = create(:oauth_application, :pending, name: "Newer")

      newer.reject
      newer.rejection_reason = "Not a real client"
      newer.save!

      notification = AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review")
      assert_not notification.archived?
      assert_equal "1 OAuth application awaiting review", notification.title
      assert_match older.name, notification.body
      assert_equal older, notification.record
      assert_equal 2, notification.occurrences
    end

    test "a review notification already read is archived once the queue empties" do
      admin_user = create(:admin_user, :super_admin)
      application = create(:oauth_application, :pending)
      AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review").mark_as_read!

      application.approve
      application.save!

      assert_predicate AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review"), :archived?
    end

    test "rejecting an approved application leaves the review notification alone" do
      admin_user = create(:admin_user, :super_admin)
      create(:oauth_application, :pending)
      approved = create(:oauth_application)
      notification = AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review")

      assert_no_changes -> { notification.reload.updated_at } do
        approved.reject
        approved.rejection_reason = "Abused"
        approved.save!
      end
    end

    test "deleting the last pending application archives the review notification" do
      admin_user = create(:admin_user, :super_admin)
      application = create(:oauth_application, :pending)

      application.destroy!

      assert_predicate AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review"), :archived?
    end

    test "an approved application sent back to review reports itself again" do
      admin_user = create(:admin_user, :super_admin)
      application = create(:oauth_application)

      application.update!(redirect_uri: "https://elsewhere.example/callback")

      notification = AdminNotification.find_by!(admin_user:, notification_type: "oauth_application_review")
      assert_equal "1 OAuth application awaiting review", notification.title
    end

    test "counts each person holding an unrevoked token once" do
      application = create(:oauth_application)
      person = create(:user)
      create_list(:oauth_access_token, 2, application:, resource_owner_id: person.id)
      create(:oauth_access_token, application:, resource_owner_id: create(:user).id)
      create(:oauth_access_token, application:, resource_owner_id: create(:user).id, revoked_at: 1.day.ago)

      assert_equal 2, application.authorized_users_count
      assert_equal 2, Oauth::Application.with_authorized_users_count.find(application.id).authorized_users_count
    end

    test "an approved application reports nothing" do
      create(:admin_user, :super_admin)

      assert_no_difference -> { AdminNotification.where(notification_type: "oauth_application_review").count } do
        create(:oauth_application)
      end
    end

    test "rejects a vector logo" do
      application = build(:oauth_application)
      application.logo.attach(
        io: StringIO.new("<svg xmlns='http://www.w3.org/2000/svg'></svg>"),
        filename: "logo.svg",
        content_type: "image/svg+xml"
      )

      assert_not application.valid?
      assert_includes application.errors.attribute_names, :logo
    end

    test "ensure_overlay! creates the overlay as an approved public client without an owner" do
      application = Oauth::Application.ensure_overlay!

      assert_predicate application, :persisted?
      assert_predicate application, :approved?
      assert_predicate application, :first_party?
      assert_not application.confidential?
      assert_nil application.owner
      assert_equal Oauth::Application::OVERLAY_UID, application.uid
    end

    test "ensure_overlay! reuses an existing overlay application" do
      first = Oauth::Application.ensure_overlay!

      assert_no_difference -> { Oauth::Application.count } do
        assert_equal first, Oauth::Application.ensure_overlay!
      end
    end

    test "ensure_overlay! moves an approved overlay to the current scopes and keeps it approved" do
      application = Oauth::Application.ensure_overlay!
      application.update_columns(scopes: "public game:write", redirect_uri: "http://127.0.0.1/old")
      approved_at = application.reload.approved_at

      Oauth::Application.ensure_overlay!

      application.reload
      assert_equal Oauth::Application::OVERLAY_SCOPES, application.scopes.to_s
      assert_equal Oauth::Application::OVERLAY_REDIRECT_URI, application.redirect_uri
      assert_predicate application, :approved?
      assert_equal approved_at, application.approved_at
      assert_predicate application, :usable_as_client?
    end

    test "editing the overlay outside ensure_overlay! still returns it to review" do
      application = Oauth::Application.ensure_overlay!

      application.update!(redirect_uri: "https://somewhere-else.example.com/callback")

      assert_predicate application.reload, :pending?
    end

    test "an application somebody registers still needs an owner" do
      application = build(:oauth_application, owner: nil)

      assert_not application.valid?
      assert_includes application.errors.attribute_names, :owner
    end
  end
end
