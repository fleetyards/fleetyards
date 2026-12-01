# frozen_string_literal: true

class CreateAdminApiTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :admin_api_tokens, id: :uuid do |t|
      t.references :admin_user, type: :uuid, null: false,
        foreign_key: {on_delete: :cascade}

      t.string :name, null: false

      # Only a keyed digest of the secret is kept, so a database leak hands out
      # no working token. The prefix is the part the admin can recognise it by.
      t.string :token_digest, null: false, index: {unique: true}
      t.string :token_prefix, null: false

      t.string :resource_access, array: true, null: false, default: []
      t.string :access_level, null: false, default: "read"

      # Null means the token never expires; revoking it is the only way out.
      t.datetime :expires_at
      t.datetime :revoked_at

      t.datetime :last_used_at
      t.string :last_used_ip

      t.timestamps
    end
  end
end
