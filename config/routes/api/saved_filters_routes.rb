# frozen_string_literal: true

resources :saved_filters, path: "saved-filters", only: %i[index create update destroy]
