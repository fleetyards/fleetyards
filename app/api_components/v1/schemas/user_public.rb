# frozen_string_literal: true

module V1
  module Schemas
    class UserPublic
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          username: {type: :string},
          displayName: {type: :string},
          avatar: ::Shared::V1::Schemas::MediaFile,
          rsiHandle: {type: :string},
          rsiHandleVerified: {type: :boolean},
          rsiHandleVerifiedVia: ::V1::Schemas::Enums::RsiHandleVerifiedViaEnum,
          citizenidProfileUrl: {type: :string},
          discord: {type: :string},
          youtube: {type: :string},
          twitch: {type: :string},
          homepage: {type: :string},
          publicHangarLoaners: {type: :boolean},
          publicHangarStats: {type: :boolean},
          hangarDefaultSort: ::V1::Schemas::Enums::NullableVehicleSortEnum,
          publicWishlist: {type: :boolean},
          fleetAwards: {type: :array, items: ::V1::Schemas::Fleets::Awards::UserFleetAwards, description: "Present when the member shows awards from fleets that share theirs"},
          supporter: {type: :boolean},
          maintainer: {type: :boolean},
          supporterTier: {type: :integer},
          supporterRecurring: {type: :boolean},
          character: {anyOf: [::V1::Schemas::DressingRoom::PublicCharacter, {type: :null}]},
          characterPortrait: {anyOf: [::Shared::V1::Schemas::MediaFile, {type: :null}]},
          flagship: {anyOf: [::V1::Schemas::PublicFlagship, {type: :null}]},
          online: {type: :boolean, description: "Only for the user's friends and fleet mates"}
        },
        additionalProperties: false,
        required: %w[username publicHangarLoaners publicHangarStats hangarDefaultSort publicWishlist supporter maintainer supporterTier supporterRecurring]
      })
    end
  end
end
