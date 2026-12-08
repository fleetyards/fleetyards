resources :ores, only: %i[index show], param: :slug
get "mining-reach", to: "mining_reach#show"
