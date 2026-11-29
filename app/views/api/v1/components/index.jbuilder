# frozen_string_literal: true

json.items do
  json.array! HardpointTree.attach(@components.to_a), partial: "api/v1/components/component", as: :component
end
json.partial! "api/shared/meta", result: @components
