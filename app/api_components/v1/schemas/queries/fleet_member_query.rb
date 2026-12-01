# frozen_string_literal: true

module V1
  module Schemas
    module Queries
      class FleetMemberQuery
        include OpenapiRuby::Components::Base

        # Shared with FleetSquadronMemberQuery, which adds what only a
        # squadron's own roster can answer: when somebody joined it.
        FILTERS = {
          searchCont: {type: :string, description: "Matches the username, the display name or the fleet nickname"},
          usernameCont: {type: :string},
          nicknameCont: {type: :string},
          nameCont: {type: :string, deprecated: true, description: "Use usernameCont instead"},
          roleIn: {type: :array, items: {type: :string}},
          stateIn: {type: :array, items: {type: :string}},
          squadronSlugIn: {type: :array, items: {type: :string}},
          withAwards: {type: :array, items: {type: :string, format: :uuid}, description: "Members currently holding every one of these awards"},
          acceptedAtGteq: {type: :string, format: :date},
          acceptedAtLteq: {type: :string, format: :date},
          invitedAtGteq: {type: :string, format: :date},
          invitedAtLteq: {type: :string, format: :date},
          requestedAtGteq: {type: :string, format: :date},
          requestedAtLteq: {type: :string, format: :date},
          declinedAtGteq: {type: :string, format: :date},
          declinedAtLteq: {type: :string, format: :date},
          inactiveSince: {type: :string, format: :date, description: "Members not active since this date, including those never active"},
          verifiedEq: {type: :boolean, description: "Whether the member is verified against the fleet's RSI org"},
          withoutRsiHandle: {type: :boolean, description: "Only members who have not given an RSI handle"},
          withoutDiscord: {type: :boolean, description: "Only members without a linked Discord account"},
          withoutSquadron: {type: :boolean, description: "Only members in no squadron or team"}
        }.freeze

        schema({
          type: :object,
          properties: FILTERS.merge(
            s: {anyOf: [{
              type: :array, items: ::Shared::V1::Schemas::Sorts::FleetMembershipSortEnum
            }, ::Shared::V1::Schemas::Sorts::FleetMembershipSortEnum]},
            sorts: {anyOf: [{
              type: :array, items: ::Shared::V1::Schemas::Sorts::FleetMembershipSortEnum
            }, ::Shared::V1::Schemas::Sorts::FleetMembershipSortEnum]}
          ),
          additionalProperties: false,
          example: {}
        })
      end
    end
  end
end
