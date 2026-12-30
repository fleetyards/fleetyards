namespace :oauth do
  # The consent page makes credentialed requests to the frontend host, which CORS
  # refuses from this one.
  get :authorize, to: redirect(status: 302) { |_params, req|
    ["#{FRONTEND_ENDPOINT}/oauth/authorize/", req.query_string.presence].compact.join("?")
  }

  post :token, to: "/doorkeeper/tokens#create", as: :token
  post :revoke, to: "/doorkeeper/tokens#revoke", as: :revoke
  post :introspect, to: "/doorkeeper/tokens#introspect", as: :introspect
end
