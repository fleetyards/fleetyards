# frozen_string_literal: true

resources :markers, only: %i[index destroy]
put "markers/:id", to: "markers#update"
put "markers/:id/squad", to: "markers#share"
delete "markers/:id/squad", to: "markers#unshare"
