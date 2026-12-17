# frozen_string_literal: true

module V1
  module Schemas
    module Fleets
      class FleetNotificationDiscordStatus
        include OpenapiRuby::Components::Base

        schema({
          type: :object,
          properties: {
            ok: {type: :boolean},
            code: {type: :string},
            message: {type: :string},
            guildId: {type: :string},
            guildName: {type: :string},
            status: {type: :integer},
            installUrl: {type: :string},
            eventsOk: {type: :boolean},
            eventsCode: {type: :string},
            rolesOk: {type: :boolean},
            rolesCode: {type: :string},
            rolesDetail: {type: :string},
            postingOk: {type: :boolean},
            postingCode: {type: :string},
            postingDetail: {type: :string},
            joinRoleOk: {type: :boolean},
            joinRoleCode: {type: :string},
            pingOk: {type: :boolean},
            pingCode: {type: :string},
            pingDetail: {type: :string}
          }
        })
      end
    end
  end
end
