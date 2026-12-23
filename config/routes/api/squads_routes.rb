# frozen_string_literal: true

# Ahead of the squads, whose code would match "events" as well.
resources :squad_events, path: "squads/events", only: %i[index] do
  post :members, action: :join, on: :member
end

resources :squads, param: :code, only: %i[create show] do
  get :current, on: :collection
  resources :members, controller: "squad_members", only: %i[create]
  delete "members/me", to: "squad_members#destroy", as: :leave
end
