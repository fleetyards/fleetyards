# frozen_string_literal: true

resources :markers, only: %i[index destroy]
put "markers/:id", to: "markers#update"
put "markers/:id/sharing", to: "markers#share"
