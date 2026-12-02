# frozen_string_literal: true

module V1
  module Schemas
    module Inputs
      class UserUpdateInput
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            avatar: {type: [:string, :null]},
            removeAvatar: {type: :boolean},
            characterAvatarHelmet: {type: [:string, :null], description: "Signed blob id of your default outfit drawn with its helmet"},
            characterAvatarBare: {type: [:string, :null], description: "Signed blob id of your default outfit drawn without its helmet"},
            avatarSource: ::V1::Schemas::Enums::UserAvatarSourceEnum,
            publicCharacterFace: {type: :boolean, description: "Shows your own character on your default outfit to whoever can see your hangar; otherwise the game's default face"},
            rsiHandle: {type: [:string, :null]},
            displayName: {type: [:string, :null], maxLength: ::User::DISPLAY_NAME_LIMIT},
            homepage: {type: [:string, :null]},
            discord: {type: [:string, :null]},
            youtube: {type: [:string, :null]},
            twitch: {type: [:string, :null]},
            dateFormat: ::V1::Schemas::Enums::UserDateFormatEnum,
            publicHangar: {type: :boolean},
            publicHangarLoaners: {type: :boolean},
            publicHangarStats: {type: :boolean},
            hangarDefaultSort: ::V1::Schemas::Enums::NullableVehicleSortEnum,
            publicWishlist: {type: :boolean},
            publicFleetAwards: {type: :boolean, description: "Show awards from fleets that share theirs on the public profile"},
            friendsHangar: {type: :boolean},
            friendsHangarStats: {type: :boolean},
            friendsWishlist: {type: :boolean},
            hideOwner: {type: :boolean},
            newVehiclesPublic: {type: :boolean},
            tracking: {type: :boolean},
            showOnlineStatus: {type: :boolean},
            supporterListed: {type: [:boolean, :null]},
            location: {type: [:string, :null]},
            # One of our places the current system text names, where it is one.
            currentLocationId: {type: [:string, :null], format: :uuid},
            currentSystem: {type: [:string, :null]}
          },
          additionalProperties: false
        })
      end
    end
  end
end
