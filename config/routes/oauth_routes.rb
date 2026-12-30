oauth_options = {
  host: Rails.configuration.app.domain,
  constraints: ->(req) { req.subdomain.blank? || %w[admin api docs].exclude?(req.subdomain) }
}.compact

use_doorkeeper_openid_connect

namespace :oauth, **oauth_options do
  get "client-metadata.json", to: "client_metadata#show", as: :client_metadata
  # A lambda passed to `get` replaces the host constraint of the namespace; one
  # on a surrounding block is checked in addition to it.
  constraints ->(req) { req.format.html? } do
    get :authorize, to: "/frontend/base#index", as: :authorization
  end
  constraints ->(req) { !req.format.html? } do
    get :authorize, to: "/oauth/authorizations#new", as: nil
  end
  post :authorize, to: "/oauth/authorizations#create"
  delete :authorize, to: "/oauth/authorizations#destroy"

  post :token, to: "/doorkeeper/tokens#create"
  post :revoke, to: "/doorkeeper/tokens#revoke"
  post :introspect, to: "/doorkeeper/tokens#introspect"

  scope format: true, constraints: {format: "yaml"} do
    get ":api_version/schema" => "schema#index", :as => :schema
  end
end
