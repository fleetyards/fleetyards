# frozen_string_literal: true

require "test_helper"
require "support/import_wrapping_job_tests"

module Loaders
  class ModelsJobTest < ActiveJob::TestCase
    include ImportWrappingJobTests

    setup do
      @admin_user = create(:admin_user, resource_access: [:models])
      AdminNotificationsChannel.stubs(:broadcast_to)
    end

    test "#perform reports what the run changed" do
      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_not_nil notification
      assert_equal "info", notification.severity
      assert_includes notification.body, "Models added"
    end

    test "#perform reports focus wording no key fits" do
      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        create(:model, name: "Vulture", rsi_focus: "Escort")
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(admin_user: @admin_user, notification_type: "unplaced_foci")

      assert_includes notification.body, "Vulture"
    end

    test "#perform starts the follow-ups only once the matrix is in" do
      Sidekiq::Worker.clear_all
      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)

      ::Loaders::ModelsJob.new.perform(@admin_user.id, %w[loaners paints])

      assert_equal 1, Loaders::LoanerJob.jobs.size
      assert_equal 1, Loaders::PaintsImportJob.jobs.size
    end

    test "#perform starts the other follow-ups when one cannot be queued" do
      Sidekiq::Worker.clear_all
      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)
      Loaders::PaintsImportJob.stubs(:perform_async).raises(RedisClient::CannotConnectError, "Redis is down")
      Appsignal.expects(:report_error).once

      ::Loaders::ModelsJob.new.perform(@admin_user.id, %w[paints loaners])

      assert_predicate Imports::ModelsImport.last, :finished?
      assert_equal 1, Loaders::LoanerJob.jobs.size
    end

    test "#perform starts no follow-up when the matrix fails" do
      Sidekiq::Worker.clear_all
      Rsi::ModelsLoader.any_instance.stubs(:all).raises(StandardError, "RSI is down")

      assert_raises(StandardError) { ::Loaders::ModelsJob.new.perform(@admin_user.id, %w[loaners]) }

      assert_equal 0, Loaders::LoanerJob.jobs.size
    end

    # A quiet run is the normal case for a matrix that moves a few times a
    # month, so it must not open an issue nobody can close.
    test "#perform never opens an issue" do
      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)
      GithubIssueCreator.expects(:new).never

      ::Loaders::ModelsJob.new.perform
    end

    test "#perform warns about the ships the run skipped, without opening an issue" do
      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)
      Rsi::ModelsLoader.any_instance.stubs(:skipped_ships).returns({"MDC" => "Validation failed: Size is not included in the list"})
      GithubIssueCreator.expects(:new).never

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_equal "warning", notification.severity
      assert_includes notification.body, "### Skipped\n\n- **MDC**: Validation failed: Size is not included in the list"
      assert_predicate Imports::ModelsImport.last, :finished?
    end

    test "#perform names the models the run added" do
      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        create(:model, name: "Spirit C1")
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "Spirit C1"
    end

    test "#perform names the models the run updated, and the fields that moved" do
      model = create(:model, name: "Carrack", cargo: 456)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(cargo: 400)
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**: cargo"
    end

    # The matrix writes `rsi_mass` on every run but `mass` only when RSI moved
    # `time_modified`, so a shadow moving alone is a value we declined.
    test "#perform separates a matrix value the run did not adopt" do
      model = create(:model, name: "Idris P", mass: 40_000, rsi_mass: 40_000, cargo: 100)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(rsi_mass: 52_000, cargo: 120, rsi_cargo: 120)
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Idris P**: cargo (matrix only: mass)"
    end

    # The loader also writes `last_updated_at` and the store image, neither of
    # which paper_trail watches. Such a run still has a model to name.
    test "#perform names an updated model paper_trail did not watch" do
      model = create(:model, name: "Carrack")

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(last_updated_at: Time.current)
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**"
      assert_not_includes notification.body, "- **Carrack**:"
    end

    test "#perform names a model the run published" do
      model = create(:model, name: "Carrack", hidden: true)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(hidden: false)
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**: hidden"
    end

    test "#perform names what moved in the pledge store" do
      model = create(:model, name: "Carrack")

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(on_sale: true, ccu_on_sale: true)
        true
      end
      Rsi::PledgeStoreLoader.any_instance.stubs(:changed_fields).returns({model.id => %w[ccu_on_sale on_sale]})

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**: store: ccu_on_sale, on_sale"
    end

    test "#perform names the ships on sale that no cart can take on their own" do
      model = create(:model, name: "Aurora Mk I MR")

      Rsi::ModelsLoader.any_instance.stubs(:all).returns(nil)
      Rsi::PledgeStoreLoader.any_instance.stubs(:without_standalone).returns([model])

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "### On sale without a standalone ship\n\n- **Aurora Mk I MR**"
    end

    test "#perform names a store move beside what the matrix changed" do
      model = create(:model, name: "Idris P", mass: 40_000, rsi_mass: 40_000, cargo: 100)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(rsi_mass: 52_000, cargo: 120, ccu_on_sale: true)
        true
      end
      Rsi::PledgeStoreLoader.any_instance.stubs(:changed_fields).returns({model.id => %w[ccu_on_sale]})

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Idris P**: cargo (matrix only: mass; store: ccu_on_sale)"
    end

    # `pledge_price` is audited, but it is the store that moved it, not the matrix.
    test "#perform names an audited store column only under the store" do
      model = create(:model, name: "Carrack", pledge_price: 400)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(pledge_price: 450, rsi_pledge_value: 45_000)
        true
      end
      Rsi::PledgeStoreLoader.any_instance.stubs(:changed_fields).returns({model.id => %w[pledge_price rsi_pledge_value]})

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**: store: pledge_price, rsi_pledge_value"
    end

    test "#perform does not credit the store with an edit it did not make" do
      model = create(:model, name: "Carrack", on_sale: false)

      Rsi::ModelsLoader.any_instance.stubs(:all).with do
        model.update!(on_sale: true)
        true
      end

      ::Loaders::ModelsJob.new.perform

      notification = AdminNotification.find_by(
        admin_user: @admin_user, notification_type: "ship_matrix_import"
      )

      assert_includes notification.body, "- **Carrack**"
      assert_not_includes notification.body, "store:"
    end

    test "#perform creates an import, runs the loader, and finishes the import" do
      assert_import_wrapping_job_success(
        job_class: ::Loaders::ModelsJob,
        import_class: Imports::ModelsImport,
        loader_class: Rsi::ModelsLoader,
        loader_method: :all,
        before_perform: -> {
          loader = Rsi::ModelsLoader.new
          loader.stubs(:store_changes).returns({})
          loader.stubs(:without_standalone).returns([])
          loader.stubs(:skipped_ships).returns({})
        }
      )
    end

    test "#perform marks import as failed on error" do
      assert_import_wrapping_job_failure(
        job_class: ::Loaders::ModelsJob,
        import_class: Imports::ModelsImport,
        loader_class: Rsi::ModelsLoader,
        loader_method: :all
      )
    end
  end
end
