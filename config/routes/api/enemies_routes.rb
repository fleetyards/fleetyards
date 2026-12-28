# frozen_string_literal: true

resources :enemies, param: :name, only: %i[index destroy]
put "enemies/:name", to: "enemies#update"
