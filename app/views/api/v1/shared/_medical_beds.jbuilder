# frozen_string_literal: true

medical_beds = medical_beds.with_indifferent_access

json.tiers do
  json.array! medical_beds[:tiers], partial: "api/v1/shared/medical_bed_tier", as: :medical_bed_tier
end
json.respawn_beds medical_beds[:respawn_beds]
