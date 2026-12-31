# frozen_string_literal: true

require "asyncapi_helper"

class MarkersChannelTest < AsyncapiTestCase
  asyncapi_schema "cable/v1/schema"

  channel "markers:user:{userId}", channel_class: MarkersChannel do
    parameter :userId, description: "The connected user; clients pass nothing"

    broadcast "A marker the user may see came, changed or went" do
      operationId "receiveMarkersChanged"
      message ::Cable::V1::Schemas::MarkersChangedMessage
    end
  end

  test "tells the user's other clients about a new marker" do
    user = create(:user)

    payloads = assert_asyncapi_broadcast(params: {userId: user.id}) { create(:marker, user:) }

    assert_equal "changed", payloads.first["type"]
  end
end
