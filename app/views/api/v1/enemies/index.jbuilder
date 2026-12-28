# frozen_string_literal: true

json.array! @enemies, partial: "api/v1/enemies/enemy", as: :enemy
