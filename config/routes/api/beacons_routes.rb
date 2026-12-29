# frozen_string_literal: true

resources :beacons, only: %i[index create] do
  member do
    put :close
    post :response, action: :respond
    delete :response, action: :withdraw
    delete "helpers/:user_id", action: :decline, as: :helper
  end
end
