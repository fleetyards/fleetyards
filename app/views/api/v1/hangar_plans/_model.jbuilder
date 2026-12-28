# frozen_string_literal: true

# A plan names the same ship many times over, and signing its picture's urls is
# most of what rendering it costs, so each ship is rendered once per response.
@hangar_plan_model_payloads ||= {}
payload = @hangar_plan_model_payloads[model.id] ||= JbuilderTemplate.new(self) { |ship|
  ship.partial! "api/v1/hangar_plans/model_payload", model:
}.attributes!

json.merge! payload
