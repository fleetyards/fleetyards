# frozen_string_literal: true

module V1
  module Schemas
    class User
      include OpenapiRuby::Components::Base

      schema({
        type: :object,
        properties: {
          id: {type: :string, format: :uuid},
          username: {type: :string},
          displayName: {type: :string},
          email: {type: :string},
          unconfirmedEmail: {type: :string},
          avatar: ::Shared::V1::Schemas::MediaFile,
          shownAvatar: ::Shared::V1::Schemas::MediaFile,
          characterAvatarHelmet: ::Shared::V1::Schemas::MediaFile,
          characterAvatarBare: ::Shared::V1::Schemas::MediaFile,
          avatarSource: ::V1::Schemas::Enums::UserAvatarSourceEnum,
          defaultOutfitId: {type: [:string, :null], format: :uuid},
          publicCharacterFace: {type: :boolean},
          rsiHandle: {type: :string},
          rsiHandleVerified: {type: :boolean},
          rsiHandleVerifiedVia: ::V1::Schemas::Enums::RsiHandleVerifiedViaEnum,
          citizenidProfileUrl: {type: :string},
          discord: {type: :string},
          youtube: {type: :string},
          twitch: {type: :string},
          homepage: {type: :string},
          location: {type: :string},
          currentLocation: {anyOf: [::Shared::V1::Schemas::LocationLink, {type: :null}]},
          currentSystem: {type: :string},
          currentSystemCode: {type: :string},
          dateFormat: ::V1::Schemas::Enums::UserDateFormatEnum,
          publicHangar: {type: :boolean},
          publicHangarUrl: {type: :string},
          publicHangarLoaners: {type: :boolean},
          publicHangarStats: {type: :boolean},
          hangarDefaultSort: ::V1::Schemas::Enums::NullableVehicleSortEnum,
          publicWishlist: {type: :boolean},
          publicFleetAwards: {type: :boolean},
          publicWishlistUrl: {type: :string},
          friendsHangar: {type: :boolean},
          friendsHangarStats: {type: :boolean},
          friendsWishlist: {type: :boolean},
          hideOwner: {type: :boolean},
          newVehiclesPublic: {type: :boolean},
          tracking: {type: :boolean},
          showOnlineStatus: {type: :boolean},
          supporter: {type: :boolean},
          maintainer: {type: :boolean},
          supporterTier: {type: :integer},
          supporterRecurring: {type: :boolean},
          # Null until the supporter answers: each donation then keeps the
          # visibility its payment platform reported.
          supporterListed: {type: [:boolean, :null]},
          supporterUntil: {type: :string, format: :date},
          twoFactorRequired: {type: :boolean},
          twoFactorQrCodeUrl: {type: :string},
          twoFactorProvisioningUrl: {type: :string},
          hangarUpdatedAt: {type: :string, format: "date-time"},
          rsiStoreCredit: {type: [:number, :null], description: "The store credit the last hangar sync read from RSI"},
          resourceAccess: {type: :array, items: ::V1::Schemas::Enums::UserResourceAccessEnum},
          authConnections: {type: :array, items: {"$ref": "#/components/schemas/OmniauthProviderEnum"}},
          passwordSetManually: {type: :boolean},
          oauthOnly: {type: :boolean},
          placeholderEmail: {type: :boolean},
          createdAt: {type: :string, format: "date-time"},
          updatedAt: {type: :string, format: "date-time"}
        },
        additionalProperties: false,
        required: %w[
          username email avatarSource defaultOutfitId publicCharacterFace dateFormat publicHangar publicHangarLoaners publicHangarStats hangarDefaultSort publicWishlist publicFleetAwards friendsHangar friendsHangarStats friendsWishlist hideOwner newVehiclesPublic tracking showOnlineStatus supporter maintainer supporterTier supporterRecurring
          twoFactorRequired resourceAccess authConnections passwordSetManually oauthOnly placeholderEmail createdAt updatedAt
        ]
      })
    end
  end
end
