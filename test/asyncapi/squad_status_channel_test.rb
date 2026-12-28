# frozen_string_literal: true

require "asyncapi_helper"

class SquadStatusChannelTest < AsyncapiTestCase
  asyncapi_schema "cable/v1/schema"

  channel "squad:{code}", channel_class: SquadStatusChannel do
    parameter :code,
      description: "The squad's join code; only members may subscribe"

    broadcast "A member's live status, or somebody joining or leaving" do
      operationId "receiveSquadStatus"
      message ::Cable::V1::Schemas::SquadStatusMessage
      message ::Cable::V1::Schemas::SquadMembershipMessage
    end

    publish "The member's own live status" do
      operationId "sendSquadStatus"
      message ::Cable::V1::Schemas::SquadStatusPublishMessage
    end
  end

  setup do
    Squad.reset!
    @user = create(:user)
    @other = create(:user)
    @squad = Squad.create!(@user)
  end

  teardown do
    Squad.reset!
  end

  test "broadcasts a member's status" do
    status = SquadStatus.sanitize({
      "condition" => "downed",
      "since" => "2026-12-18T12:28:07Z",
      "health" => {"current" => 8, "max" => 100},
      "oxygen" => {"current" => 1, "max" => 1},
      "heartRate" => 142,
      "breathable" => true,
      "ship" => {"className" => "ANVL_Carrack", "hull" => 0.55, "shields" => 0.9, "underFire" => true},
      "location" => {"id" => "Nyx1", "displayName" => "Nyx I", "hierarchy" => [{"id" => "NyxSolarSystem", "displayName" => "Nyx System"}, {"id" => "Nyx1", "displayName" => "Nyx I"}]},
      "quantumTravel" => {"etaSeconds" => 83.4, "destination" => {"id" => "BaijiniPoint", "displayName" => "Baijini Point"}},
      "shard" => "pub_euw1b_13459838_110"
    })

    payloads = assert_asyncapi_broadcast(params: {code: @squad.code}) do
      @squad.publish_status(@user.id, Squad.user_payload(@user), status)
    end

    assert_equal "status", payloads.first["type"]
    assert_equal "downed", payloads.first["status"]["condition"]
  end

  test "broadcasts a join" do
    payloads = assert_asyncapi_broadcast(params: {code: @squad.code}) do
      Squad.join(@squad.code, @other)
    end

    assert_equal "joined", payloads.first["type"]
    assert_equal @other.id, payloads.first["user"]["id"]
  end

  test "broadcasts a leave" do
    Squad.join(@squad.code, @other)

    payloads = assert_asyncapi_broadcast(params: {code: @squad.code}) do
      Squad.leave(@other)
    end

    assert_equal "left", payloads.first["type"]
  end
end
