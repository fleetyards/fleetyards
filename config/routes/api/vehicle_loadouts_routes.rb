resources :loadouts, only: %i[index show create update destroy] do
  member do
    get :slots
    get :problems
  end
end

resources :vehicles, only: [] do
  resources :loadouts, controller: "vehicle_loadouts", only: %i[index show create update destroy] do
    member do
      put :activate
      delete :activate, action: :deactivate
      get :slots
      get :problems
    end
  end
end
