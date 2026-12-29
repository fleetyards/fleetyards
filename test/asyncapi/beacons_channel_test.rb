# frozen_string_literal: true

require "asyncapi_helper"

class BeaconsChannelTest < AsyncapiTestCase
  asyncapi_schema "cable/v1/schema"

  channel "beacons:user:{userId}", channel_class: BeaconsChannel do
    parameter :userId, description: "The connected user; clients pass nothing"

    broadcast "A beacon the user may see came, changed or went" do
      operationId "receiveBeaconsChanged"
      message ::Cable::V1::Schemas::BeaconsChangedMessage
    end
  end

  test "tells the caller about a helper" do
    beacon = create(:beacon, to: [create(:fleet)])

    payloads = assert_asyncapi_broadcast(params: {userId: beacon.user_id}) do
      beacon.respond(create(:user))
    end

    assert_equal beacon.id, payloads.first["id"]
  end
end
