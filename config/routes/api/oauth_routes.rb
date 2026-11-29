namespace :oauth do
  post :token, to: "/doorkeeper/tokens#create", as: :token
  post :revoke, to: "/doorkeeper/tokens#revoke", as: :revoke
  post :introspect, to: "/doorkeeper/tokens#introspect", as: :introspect
end
