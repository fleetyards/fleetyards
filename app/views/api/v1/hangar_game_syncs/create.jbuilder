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
json.results @result.sessions do |session|
  json.session_id session.id
  json.status session.outcome.camelize(:lower)
  json.vehicle_id session.vehicle_id
  json.log_entry_id session.log_entry_id
  json.candidates session.vehicles || [] do |vehicle|
    label = vehicle.name.presence || vehicle.serial.presence
    json.id vehicle.id
    json.name label ? "#{session.model.name} \"#{label}\"" : session.model.name
  end
  if session.model
    json.model do
      json.id session.model.id
      json.name session.model.name
      json.slug session.model.slug
    end
  end
end
json.unmatched_locations @result.unmatched_locations do |node|
  json.id node[:id]
  json.display_name node[:display_name]
end
json.wallet_stored @result.wallet_stored
json.contract_stored @result.contract_stored
