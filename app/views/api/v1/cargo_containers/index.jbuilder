# frozen_string_literal: true

json.array! @cargo_containers do |container|
  json.key container.sc_key
  json.name container.name
  json.size container.size.to_f
  json.default container.default
  json.commodities container.commodities.map(&:slug).sort
  json.holo_textured do
    json.partial! "api/v1/shared/file", record: container, attr: :holo_textured
  end
end
