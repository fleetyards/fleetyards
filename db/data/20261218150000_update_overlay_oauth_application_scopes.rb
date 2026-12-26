# frozen_string_literal: true

class UpdateOverlayOauthApplicationScopes < ActiveRecord::Migration[8.1]
  def up
    Oauth::Application.ensure_overlay!
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
