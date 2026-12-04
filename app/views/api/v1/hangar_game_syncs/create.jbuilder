# frozen_string_literal: true

json.sessions @result.sessions do |session|
  json.id session.id
  json.outcome session.outcome
  json.vehicle_id session.vehicle_id
  json.log_entry_id session.log_entry_id
  json.vehicle_ids session.vehicle_ids
  json.model_id session.model_id
  json.held_as_loaner session.held_as_loaner
end
json.unmatched_locations @result.unmatched_locations do |node|
  json.id node[:id]
  json.display_name node[:display_name]
end
json.wallet_stored @result.wallet_stored
json.contract_stored @result.contract_stored
