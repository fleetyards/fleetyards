# frozen_string_literal: true

resources :squads, param: :code, only: %i[create show] do
  get :current, on: :collection
  resources :members, controller: "squad_members", only: %i[create]
  delete "members/me", to: "squad_members#destroy", as: :leave
end
