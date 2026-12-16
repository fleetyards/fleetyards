# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      module Events
        class FleetEvent
          include OpenapiRuby::Components::Base

          schema({
            type: :object,
            properties: {
              id: {type: :string, format: :uuid},
              fleetId: {type: :string, format: :uuid},
              missionId: {type: :string, format: :uuid},
              title: {type: :string},
              slug: {type: :string},
              description: {type: :string},
              briefing: {type: :string},
              status: ::V1::Schemas::Enums::FleetEventStatusEnum,
              startsAt: {type: :string, format: "date-time"},
              endsAt: {type: :string, format: "date-time"},
              timezone: {type: :string},
              location: {type: :string},
              meetupLocation: {type: :string},
              linkedLocation: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              linkedMeetupLocation: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              # The system the linked location is in, which the Task Forces
              # stationed there are matched against.
              linkedSystem: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
              visibility: ::V1::Schemas::Enums::FleetEventVisibilityEnum,
              fleetSquadrons: {
                type: :array,
                items: ::V1::Schemas::Fleets::Squadrons::FleetSquadronRef
              },
              category: ::V1::Schemas::Enums::MissionCategoryEnum,
              scenario: {type: :string},
              coverImagePreset: {type: :string},
              coverImage: ::Shared::V1::Schemas::MediaFile,
              maxAttendees: {type: :integer},
              autoLockEnabled: {type: :boolean},
              # Whether a Task Force ship's owner has to be at the op to field it.
              taskForceOwnersAttend: {type: :boolean},
              autoLockMinutesBefore: {type: :integer},
              cancelledReason: {type: :string},
              signupApproval: ::V1::Schemas::Enums::FleetEventSignupApprovalEnum,
              viewerEventRole: ::V1::Schemas::Enums::FleetEventViewerRoleEnum,
              viewerSignup: {anyOf: [::V1::Schemas::Fleets::Events::FleetEventViewerSignup, {type: :null}]},
              archived: {type: :boolean},
              archivedAt: {type: :string, format: "date-time"},
              externalUid: {type: :string, format: :uuid},
              createdBy: ::V1::Schemas::UserRef,
              signupsCount: {type: :integer},
              teamCount: {type: :integer},
              past: {type: :boolean},
              signupsOpen: {type: :boolean},
              discordEventId: {type: :string},
              discordSyncedAt: {type: :string, format: "date-time"},
              discordConfigured: {type: :boolean},
              discordPublishPing: ::V1::Schemas::Enums::FleetEventDiscordPingEnum,
              discordPublishPingRoleId: {type: [:string, :null]},
              discordReminderPing: ::V1::Schemas::Enums::FleetEventDiscordPingEnum,
              discordReminderPingRoleId: {type: [:string, :null]},
              recurring: {type: :boolean},
              recurrenceInterval: ::V1::Schemas::Enums::FleetEventRecurrenceIntervalEnum,
              recurrenceUntil: {type: :string, format: :date},
              recurrenceCount: {type: :integer},
              recurrenceEvery: {type: :integer},
              recurrenceWeekdays: {type: :array, items: {type: :integer, minimum: 0, maximum: 6}},
              excludedDates: {
                type: :array,
                items: {type: :string, format: :date}
              },
              occurrenceDate: {type: :string, format: :date},
              parentEventSlug: {type: :string},
              createdAt: {type: :string, format: "date-time"},
              updatedAt: {type: :string, format: "date-time"}
            },
            required: %w[
              id fleetId title slug status startsAt timezone visibility category
              autoLockEnabled taskForceOwnersAttend archived externalUid signupApproval signupsCount teamCount past signupsOpen discordConfigured discordPublishPing discordReminderPing createdAt updatedAt
            ]
          })
        end
      end
    end
  end
end
