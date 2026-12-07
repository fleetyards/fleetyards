# frozen_string_literal: true

json.array! @ores do |ore|
  json.partial! "api/v1/ores/ore", ore:, categories: @categories.fetch(ore.id, [])
end
