# frozen_string_literal: true

json.id ore.id
json.slug ore.slug
json.name ore.name
json.categories categories
json.resistance ore.resistance&.to_f
json.instability ore.instability&.to_f

if ore.commodity
  json.commodity do
    json.name ore.commodity.name
    json.slug ore.commodity.slug
  end
else
  json.commodity nil
end
