# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_31_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "hstore"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_stat_statements"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.uuid "record_id", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_api_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "admin_user_id", null: false
    t.string "name", null: false
    t.string "token_digest", null: false
    t.string "token_prefix", null: false
    t.string "resource_access", default: [], null: false, array: true
    t.string "access_level", default: "read", null: false
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.datetime "last_used_at"
    t.string "last_used_ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_admin_api_tokens_on_admin_user_id"
    t.index ["token_digest"], name: "index_admin_api_tokens_on_token_digest", unique: true
  end

  create_table "admin_notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "admin_user_id", null: false
    t.string "notification_type", null: false
    t.string "severity", default: "info", null: false
    t.string "title", null: false
    t.text "body"
    t.string "link"
    t.string "icon"
    t.string "dedupe_key"
    t.integer "occurrences", default: 1, null: false
    t.datetime "last_occurred_at", null: false
    t.string "record_type"
    t.uuid "record_id"
    t.datetime "read_at"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "archived_at"
    t.index ["admin_user_id", "archived_at"], name: "index_admin_notifications_on_admin_user_id_and_archived_at"
    t.index ["admin_user_id", "created_at"], name: "index_admin_notifications_on_admin_user_id_and_created_at", order: { created_at: :desc }
    t.index ["admin_user_id", "notification_type", "dedupe_key"], name: "index_admin_notifications_on_dedupe", unique: true, where: "((read_at IS NULL) AND (archived_at IS NULL) AND (dedupe_key IS NOT NULL))"
    t.index ["admin_user_id", "read_at"], name: "index_admin_notifications_on_admin_user_id_and_read_at"
    t.index ["expires_at"], name: "index_admin_notifications_on_expires_at"
    t.index ["notification_type"], name: "index_admin_notifications_on_notification_type"
    t.index ["record_type", "record_id"], name: "index_admin_notifications_on_record"
  end

  create_table "admin_users", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "username", limit: 255, default: "", null: false
    t.string "email", limit: 255, default: "", null: false
    t.string "encrypted_password", limit: 255, default: "", null: false
    t.string "reset_password_token", limit: 255
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip", limit: 255
    t.string "last_sign_in_ip", limit: 255
    t.integer "failed_attempts", default: 0, null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "encrypted_otp_secret"
    t.string "encrypted_otp_secret_iv"
    t.string "encrypted_otp_secret_salt"
    t.integer "consumed_timestep"
    t.boolean "otp_required_for_login"
    t.string "otp_backup_codes", array: true
    t.string "otp_secret"
    t.string "normalized_username"
    t.string "normalized_email"
    t.boolean "super_admin", default: false
    t.string "resource_access"
    t.index ["email"], name: "index_admin_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_admin_users_on_reset_password_token", unique: true
    t.index ["username"], name: "index_admin_users_on_username", unique: true
  end

  create_table "ahoy_events", force: :cascade do |t|
    t.bigint "visit_id"
    t.uuid "user_id"
    t.string "name"
    t.jsonb "properties"
    t.datetime "time", precision: nil
    t.index ["name", "time"], name: "index_ahoy_events_on_name_and_time"
    t.index ["properties"], name: "index_ahoy_events_on_properties_jsonb_path_ops", opclass: :jsonb_path_ops, using: :gin
    t.index ["time"], name: "index_ahoy_events_on_time"
    t.index ["user_id"], name: "index_ahoy_events_on_user_id"
    t.index ["visit_id"], name: "index_ahoy_events_on_visit_id"
  end

  create_table "ahoy_visits", force: :cascade do |t|
    t.string "visit_token"
    t.string "visitor_token"
    t.uuid "user_id"
    t.string "ip"
    t.text "user_agent"
    t.text "referrer"
    t.string "referring_domain"
    t.text "landing_page"
    t.string "browser"
    t.string "os"
    t.string "device_type"
    t.datetime "started_at", precision: nil
    t.string "accept_language"
    t.boolean "installed", default: false
    t.index ["user_id"], name: "index_ahoy_visits_on_user_id"
    t.index ["visit_token"], name: "index_ahoy_visits_on_visit_token", unique: true
    t.index ["visitor_token", "started_at"], name: "index_ahoy_visits_on_visitor_token_and_started_at"
  end

  create_table "albums", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", limit: 255
    t.string "slug", limit: 255
    t.boolean "enabled", default: false, null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
  end

  create_table "announcement_deliveries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "announcement_id", null: false
    t.string "channel", null: false
    t.string "status", default: "pending", null: false
    t.string "external_id"
    t.text "error"
    t.datetime "delivered_at"
    t.integer "attempts", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "posted_parts", default: [], null: false
    t.jsonb "engagement"
    t.datetime "engagement_fetched_at"
    t.index ["announcement_id", "channel"], name: "index_announcement_deliveries_on_announcement_id_and_channel", unique: true
  end

  create_table "announcements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "title", null: false
    t.text "body", null: false
    t.string "link"
    t.string "icon"
    t.string "status", default: "draft", null: false
    t.datetime "publish_at"
    t.datetime "published_at"
    t.integer "recipients_count"
    t.boolean "notify_users", default: true, null: false
    t.boolean "post_discord", default: false, null: false
    t.boolean "post_bluesky", default: false, null: false
    t.boolean "post_x", default: false, null: false
    t.uuid "admin_user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_tested_at"
    t.text "discord_parts", default: [], null: false, array: true
    t.text "social_parts", default: [], null: false, array: true
    t.index ["publish_at"], name: "index_announcements_on_publish_at", where: "((status)::text = 'scheduled'::text)"
    t.index ["published_at"], name: "index_announcements_on_published_at", order: :desc
    t.index ["status"], name: "index_announcements_on_status"
  end

  create_table "beacon_fleets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "beacon_id", null: false
    t.uuid "fleet_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["beacon_id", "fleet_id"], name: "index_beacon_fleets_on_beacon_id_and_fleet_id", unique: true
    t.index ["fleet_id"], name: "index_beacon_fleets_on_fleet_id"
  end

  create_table "beacon_responses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "beacon_id", null: false
    t.uuid "user_id", null: false
    t.string "state", default: "coming", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["beacon_id", "user_id"], name: "index_beacon_responses_on_beacon_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_beacon_responses_on_user_id"
  end

  create_table "beacons", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "kind", null: false
    t.string "note", default: "", null: false
    t.bigint "reward"
    t.integer "helpers_wanted", default: 1, null: false
    t.string "squad_code"
    t.boolean "friends", default: false, null: false
    t.jsonb "place"
    t.jsonb "position"
    t.string "shard"
    t.datetime "expires_at", null: false
    t.datetime "closed_at"
    t.string "outcome"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_beacons_on_expires_at"
    t.index ["squad_code"], name: "index_beacons_on_squad_code", where: "(closed_at IS NULL)"
    t.index ["user_id"], name: "index_beacons_on_user_id"
    t.index ["user_id"], name: "index_beacons_on_user_id_while_open", unique: true, where: "(closed_at IS NULL)"
  end

  create_table "blueprint_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blueprint_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.string "craftable_type"
    t.uuid "craftable_id"
    t.string "category_ref"
    t.integer "craft_time"
    t.integer "slot_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blueprint_id", "environment", "version"], name: "index_blueprint_builds_on_blueprint_and_build", unique: true
    t.index ["blueprint_id"], name: "index_blueprint_builds_on_blueprint_id"
    t.index ["environment", "name"], name: "index_blueprint_builds_on_environment_and_name"
    t.index ["environment", "version"], name: "index_blueprint_builds_on_environment_and_version"
  end

  create_table "blueprint_cost_modifiers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blueprint_cost_slot_id", null: false
    t.string "property_ref"
    t.string "property_key"
    t.string "name"
    t.string "unit_format"
    t.string "ramp", null: false
    t.integer "start_quality"
    t.integer "end_quality"
    t.decimal "modifier_at_start", precision: 12, scale: 4
    t.decimal "modifier_at_end", precision: 12, scale: 4
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blueprint_cost_slot_id", "position"], name: "index_blueprint_cost_modifiers_on_slot_and_position", unique: true
    t.index ["blueprint_cost_slot_id"], name: "index_blueprint_cost_modifiers_on_slot"
  end

  create_table "blueprint_cost_options", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blueprint_cost_slot_id", null: false
    t.uuid "commodity_id"
    t.string "commodity_key"
    t.string "cost_type", null: false
    t.decimal "quantity", precision: 12, scale: 4
    t.integer "min_quality"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blueprint_cost_slot_id", "position"], name: "index_blueprint_cost_options_on_slot_and_position", unique: true
    t.index ["blueprint_cost_slot_id"], name: "index_blueprint_cost_options_on_slot"
    t.index ["commodity_id"], name: "index_blueprint_cost_options_on_commodity_id"
  end

  create_table "blueprint_cost_slots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blueprint_build_id", null: false
    t.integer "position", null: false
    t.string "sc_key"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blueprint_build_id", "position"], name: "index_blueprint_cost_slots_on_build_and_position", unique: true
    t.index ["blueprint_build_id"], name: "index_blueprint_cost_slots_on_build"
  end

  create_table "blueprint_sources", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blueprint_build_id", null: false
    t.string "kind", null: false
    t.string "pool_sc_ref", null: false
    t.string "pool_key"
    t.string "pool_group"
    t.decimal "weight", precision: 8, scale: 3
    t.string "org_ref"
    t.string "org_name"
    t.string "source_key"
    t.string "mission_name"
    t.string "min_standing"
    t.string "max_standing"
    t.integer "min_points"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "alignment"
    t.index ["blueprint_build_id", "position"], name: "index_blueprint_sources_on_build_and_position", unique: true
    t.index ["blueprint_build_id"], name: "index_blueprint_sources_on_build"
    t.index ["org_name"], name: "index_blueprint_sources_on_org_name"
  end

  create_table "blueprints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_ref", null: false
    t.string "sc_key", null: false
    t.string "slug", null: false
    t.string "name"
    t.string "craftable_type"
    t.uuid "craftable_id"
    t.string "category_ref"
    t.integer "craft_time"
    t.integer "slot_count"
    t.string "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "name_key"
    t.index ["craftable_type", "craftable_id"], name: "index_blueprints_on_craftable_type_and_craftable_id"
    t.index ["sc_key"], name: "index_blueprints_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_blueprints_on_sc_ref", unique: true
    t.index ["slug"], name: "index_blueprints_on_slug", unique: true
    t.index ["version"], name: "index_blueprints_on_version"
  end

  create_table "buyback_pledges", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "rsi_pledge_id", null: false
    t.string "kind", null: false
    t.string "name", null: false
    t.boolean "upgraded", default: false, null: false
    t.date "reclaimed_on"
    t.string "contained"
    t.string "image_url"
    t.integer "upgrade_from_ship_id"
    t.integer "upgrade_to_ship_id"
    t.integer "upgrade_to_sku_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "available", default: true, null: false
    t.decimal "price", precision: 15, scale: 2
    t.integer "insurance_months"
    t.boolean "lifetime_insurance", default: false, null: false
    t.datetime "details_synced_at"
    t.integer "rsi_page"
    t.string "ship_names", array: true
    t.index ["user_id", "rsi_pledge_id"], name: "index_buyback_pledges_on_user_id_and_rsi_pledge_id", unique: true
  end

  create_table "cargo_container_commodities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "cargo_container_id", null: false
    t.uuid "commodity_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cargo_container_id", "commodity_id"], name: "index_cargo_container_commodities_on_container_and_commodity", unique: true
    t.index ["commodity_id"], name: "index_cargo_container_commodities_on_commodity_id"
  end

  create_table "cargo_containers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_key", null: false
    t.string "name", null: false
    t.decimal "size", precision: 16, scale: 8, null: false
    t.boolean "default", default: false, null: false
    t.string "item_views_digest"
    t.jsonb "item_view_md5s", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sc_key"], name: "index_cargo_containers_on_sc_key", unique: true
  end

  create_table "cargo_frames", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_key", null: false
    t.string "item_views_digest"
    t.jsonb "item_view_md5s", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sc_key"], name: "index_cargo_frames_on_sc_key", unique: true
  end

  create_table "cargo_hold_container_capacities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "cargo_hold_id", null: false
    t.integer "container_size_scu", null: false
    t.integer "max_quantity", default: 0, null: false
    t.string "best_orientation"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cargo_hold_id", "container_size_scu"], name: "index_cargo_hold_capacities_on_hold_and_size", unique: true
    t.index ["container_size_scu"], name: "index_cargo_hold_container_capacities_on_container_size_scu"
    t.index ["max_quantity"], name: "index_cargo_hold_container_capacities_on_max_quantity"
  end

  create_table "cargo_holds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.decimal "dimension_x", precision: 15, scale: 2, null: false
    t.decimal "dimension_y", precision: 15, scale: 2, null: false
    t.decimal "dimension_z", precision: 15, scale: 2, null: false
    t.decimal "capacity_scu", precision: 15, scale: 2, null: false
    t.integer "max_container_size_scu", null: false
    t.decimal "max_container_dimension_x", precision: 15, scale: 2
    t.decimal "max_container_dimension_y", precision: 15, scale: 2
    t.decimal "max_container_dimension_z", precision: 15, scale: 2
    t.integer "min_container_size_scu"
    t.decimal "min_container_dimension_x", precision: 15, scale: 2
    t.decimal "min_container_dimension_y", precision: 15, scale: 2
    t.decimal "min_container_dimension_z", precision: 15, scale: 2
    t.string "name"
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "parent_type", null: false
    t.uuid "parent_id", null: false
    t.integer "max_loadable_container_size_scu"
    t.index ["capacity_scu"], name: "index_cargo_holds_on_capacity_scu"
    t.index ["parent_type", "parent_id", "max_container_size_scu"], name: "index_cargo_holds_on_parent_and_max_container_size"
  end

  create_table "cart_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "cart_id", null: false
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.uuid "item_price_id"
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cart_id", "item_type", "item_id"], name: "index_cart_items_on_cart_id_and_item_type_and_item_id", unique: true
    t.index ["item_price_id"], name: "index_cart_items_on_item_price_id"
    t.index ["item_type", "item_id"], name: "index_cart_items_on_item_type_and_item_id"
  end

  create_table "carts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_carts_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_carts_on_user_id_active", unique: true, where: "active"
  end

  create_table "character_assets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "path", null: false
    t.string "etag"
    t.bigint "size"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["path"], name: "index_character_assets_on_path", unique: true
  end

  create_table "character_bodies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "views_digest"
    t.jsonb "view_md5s", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "clips", default: [], null: false
    t.jsonb "weapon_in_hand"
    t.jsonb "lighting", default: [], null: false
    t.string "face_library"
    t.string "faces_digest"
    t.jsonb "face_md5s", default: {}, null: false
    t.string "skin_tone"
    t.string "default_digest"
    t.jsonb "default_md5s", default: {}, null: false
    t.jsonb "resolved"
    t.string "resolved_digest"
    t.jsonb "hold_poses", default: [], null: false
    t.index ["key"], name: "index_character_bodies_on_key", unique: true
  end

  create_table "character_faces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.string "token", null: false
    t.string "body", null: false
    t.string "dna_stamp"
    t.string "gender_hash"
    t.integer "format_version", null: false
    t.string "game_version"
    t.jsonb "resolved"
    t.string "resolved_digest"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_character_faces_on_token", unique: true
    t.index ["user_id", "name"], name: "index_character_faces_on_user_id_and_name", unique: true
    t.index ["user_id"], name: "index_character_faces_on_user_id"
  end

  create_table "commodities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_key"
    t.string "sc_ref"
    t.string "slug"
    t.string "version"
    t.integer "uex_id"
    t.string "uex_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "refines_into_id"
    t.index ["refines_into_id"], name: "index_commodities_on_refines_into_id"
    t.index ["sc_key"], name: "index_commodities_on_sc_key", unique: true
    t.index ["slug"], name: "index_commodities_on_slug", unique: true
    t.index ["uex_code"], name: "index_commodities_on_uex_code"
  end

  create_table "commodity_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "commodity_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.string "commodity_type"
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "counted", default: false, null: false
    t.decimal "piece_volume", precision: 16, scale: 8
    t.boolean "consumable", default: false, null: false
    t.decimal "container_sizes", precision: 16, scale: 8, default: [], null: false, array: true
    t.index ["commodity_id", "environment", "version"], name: "index_commodity_builds_on_commodity_and_build", unique: true
    t.index ["environment", "commodity_type"], name: "index_commodity_builds_on_environment_and_commodity_type"
    t.index ["environment", "version"], name: "index_commodity_builds_on_environment_and_version"
  end

  create_table "compare_images", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "slug_set", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "share_key"
    t.string "short_code"
    t.string "kind", default: "models", null: false
    t.index ["kind", "share_key"], name: "index_compare_images_on_kind_and_share_key", unique: true, where: "(share_key IS NOT NULL)"
    t.index ["kind", "slug_set"], name: "index_compare_images_on_kind_and_slug_set", unique: true
    t.index ["short_code"], name: "index_compare_images_on_short_code", unique: true, where: "(short_code IS NOT NULL)"
  end

  create_table "component_build_changes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "component_id", null: false
    t.string "environment", null: false
    t.string "from_version", null: false
    t.string "to_version", null: false
    t.string "field", null: false
    t.text "old_value"
    t.text "new_value"
    t.datetime "recorded_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["component_id", "environment", "to_version", "field"], name: "index_component_build_changes_on_component_and_field", unique: true
    t.index ["environment", "to_version"], name: "index_component_build_changes_on_build"
    t.index ["recorded_at"], name: "index_component_build_changes_on_recorded_at"
  end

  create_table "component_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "component_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.uuid "manufacturer_id"
    t.string "name"
    t.text "description"
    t.string "size"
    t.string "grade"
    t.integer "item_class"
    t.string "component_type"
    t.string "component_sub_type"
    t.string "category"
    t.string "durability"
    t.string "power_connection"
    t.string "heat_connection"
    t.string "ammunition"
    t.string "inventory_consumption"
    t.integer "tracking_signal"
    t.boolean "hidden", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "tags"
    t.string "required_tags"
    t.jsonb "type_data"
    t.jsonb "cargo_dimensions"
    t.string "cargo_frame"
    t.index ["component_id", "environment", "version"], name: "index_component_builds_on_component_and_build", unique: true
    t.index ["environment", "version"], name: "index_component_builds_on_environment_and_version"
    t.index ["manufacturer_id"], name: "index_component_builds_on_manufacturer_id"
  end

  create_table "component_hardpoint_transforms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "component_id", null: false
    t.jsonb "data"
    t.jsonb "doors"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["component_id"], name: "index_component_hardpoint_transforms_on_component_id", unique: true
  end

  create_table "components", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", limit: 255
    t.string "size", limit: 255
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.uuid "manufacturer_id"
    t.string "slug"
    t.text "description"
    t.string "grade"
    t.integer "item_class"
    t.integer "tracking_signal"
    t.string "durability"
    t.string "power_connection"
    t.string "heat_connection"
    t.string "ammunition"
    t.boolean "hidden", default: false
    t.string "sc_key"
    t.string "sc_ref"
    t.string "category"
    t.string "component_type"
    t.string "component_sub_type"
    t.string "inventory_consumption"
    t.string "version"
    t.string "tags"
    t.string "required_tags"
    t.jsonb "type_data"
    t.string "item_views_digest"
    t.jsonb "item_view_md5s", default: {}, null: false
    t.jsonb "attach_points"
    t.jsonb "cargo_dimensions"
    t.string "cargo_frame"
    t.index ["manufacturer_id"], name: "index_components_on_manufacturer_id"
    t.index ["name"], name: "index_components_on_name"
    t.index ["sc_key"], name: "index_components_on_sc_key", unique: true
    t.index ["slug"], name: "index_components_on_slug", unique: true
    t.index ["version"], name: "index_components_on_version"
  end

  create_table "data_migrations", primary_key: "version", id: :string, force: :cascade do |t|
  end

  create_table "deposit_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "deposit_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.string "category"
    t.string "setting"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "scu_min", precision: 15, scale: 4
    t.decimal "scu_max", precision: 15, scale: 4
    t.decimal "mass_min", precision: 15, scale: 4
    t.decimal "mass_max", precision: 15, scale: 4
    t.decimal "decay_per_mass", precision: 7, scale: 4
    t.index ["deposit_id", "environment", "version"], name: "index_deposit_builds_on_deposit_id_and_environment_and_version", unique: true
    t.index ["deposit_id"], name: "index_deposit_builds_on_deposit_id"
    t.index ["environment", "version"], name: "index_deposit_builds_on_environment_and_version"
  end

  create_table "deposit_ores", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "deposit_build_id", null: false
    t.uuid "ore_id", null: false
    t.decimal "min_percentage", precision: 7, scale: 3, null: false
    t.decimal "max_percentage", precision: 7, scale: 3, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deposit_build_id", "ore_id"], name: "index_deposit_ores_on_deposit_build_id_and_ore_id", unique: true
    t.index ["ore_id"], name: "index_deposit_ores_on_ore_id"
  end

  create_table "deposit_spawns", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "deposit_build_id", null: false
    t.uuid "location_id"
    t.string "provider_key", null: false
    t.string "name"
    t.decimal "share", precision: 7, scale: 4, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deposit_build_id"], name: "index_deposit_spawns_on_deposit_build_id"
    t.index ["location_id"], name: "index_deposit_spawns_on_location_id"
  end

  create_table "deposits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_ref", null: false
    t.string "sc_key", null: false
    t.string "name"
    t.string "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sc_key"], name: "index_deposits_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_deposits_on_sc_ref", unique: true
  end

  create_table "discord_event_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "discord_event_id", null: false
    t.string "discord_user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["discord_event_id", "discord_user_id"], name: "index_discord_event_subscriptions_on_event_and_user", unique: true
  end

  create_table "discord_member_reads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "discord_user_id", null: false
    t.datetime "read_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id", "discord_user_id"], name: "index_discord_member_reads_on_fleet_id_and_discord_user_id", unique: true
  end

  create_table "dock_additions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "dock_id", null: false
    t.uuid "model_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dock_id", "model_id"], name: "index_dock_additions_on_dock_id_and_model_id", unique: true
    t.index ["dock_id"], name: "index_dock_additions_on_dock_id"
    t.index ["model_id"], name: "index_dock_additions_on_model_id"
  end

  create_table "dock_capacities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "dock_id", null: false
    t.integer "ladder", null: false
    t.string "size", null: false
    t.integer "quantity", default: 1, null: false
    t.boolean "display", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["dock_id", "ladder", "size"], name: "index_dock_capacities_on_dock_id_and_ladder_and_size", unique: true
    t.index ["dock_id"], name: "index_dock_capacities_on_dock_id"
    t.index ["dock_id"], name: "index_dock_capacities_on_one_display_per_dock", unique: true, where: "display"
  end

  create_table "docks", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.integer "dock_type"
    t.string "name"
    t.integer "max_ship_size"
    t.integer "min_ship_size"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "ship_size"
    t.decimal "height", precision: 15, scale: 2
    t.decimal "beam", precision: 15, scale: 2
    t.decimal "length", precision: 15, scale: 2
    t.string "group"
    t.string "parent_type", null: false
    t.uuid "parent_id", null: false
    t.integer "access"
    t.index ["parent_type", "parent_id"], name: "index_docks_on_parent_type_and_parent_id"
  end

  create_table "email_rejections", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "enemies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.string "note", default: "", null: false
    t.datetime "added_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "user_id, lower((name)::text)", name: "index_enemies_on_user_id_and_lower_name", unique: true
  end

  create_table "equipment", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "slug"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "sc_key"
    t.string "sc_ref"
    t.string "version"
    t.string "item_views_digest"
    t.jsonb "item_view_md5s", default: {}, null: false
    t.string "family_key"
    t.jsonb "attach_points"
    t.jsonb "head_wear"
    t.index ["family_key"], name: "index_equipment_on_family_key"
    t.index ["sc_key"], name: "index_equipment_on_sc_key", unique: true
    t.index ["slug"], name: "index_equipment_on_slug", unique: true
  end

  create_table "equipment_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "equipment_build_id", null: false
    t.uuid "attachment_id", null: false
    t.string "port_name", null: false
    t.string "port_type", null: false
    t.boolean "default", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["attachment_id"], name: "index_equipment_attachments_on_attachment_id"
    t.index ["equipment_build_id", "port_name", "attachment_id"], name: "index_equipment_attachments_uniqueness", unique: true
  end

  create_table "equipment_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "equipment_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.uuid "manufacturer_id"
    t.string "name"
    t.text "description"
    t.string "equipment_type"
    t.string "item_type"
    t.string "sub_type"
    t.string "weapon_class"
    t.string "size"
    t.string "grade"
    t.integer "slot"
    t.boolean "hidden", default: false
    t.decimal "rate_of_fire", precision: 15, scale: 2
    t.decimal "range", precision: 15, scale: 2
    t.decimal "storage", precision: 15, scale: 2
    t.decimal "damage_reduction", precision: 15, scale: 2
    t.string "temperature_rating"
    t.decimal "radiation_protection", precision: 15, scale: 2
    t.decimal "radiation_scrub_rate", precision: 15, scale: 2
    t.decimal "g_force_tolerance", precision: 15, scale: 2
    t.integer "core_compatibility"
    t.integer "backpack_compatibility"
    t.decimal "volume", precision: 15, scale: 6
    t.jsonb "volume_dimensions"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "fit"
    t.jsonb "stats"
    t.decimal "alpha_damage", precision: 15, scale: 2
    t.decimal "dps", precision: 15, scale: 2
    t.jsonb "inventory"
    t.index ["environment", "equipment_type"], name: "index_equipment_builds_on_environment_and_equipment_type"
    t.index ["environment", "item_type"], name: "index_equipment_builds_on_environment_and_item_type"
    t.index ["environment", "version"], name: "index_equipment_builds_on_environment_and_version"
    t.index ["equipment_id", "environment", "version"], name: "index_equipment_builds_on_equipment_and_build", unique: true
    t.index ["manufacturer_id"], name: "index_equipment_builds_on_manufacturer_id"
  end

  create_table "exchange_rates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "from_currency", null: false
    t.string "to_currency", null: false
    t.decimal "rate", precision: 16, scale: 8, null: false
    t.datetime "fetched_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["from_currency", "to_currency"], name: "index_exchange_rates_on_from_currency_and_to_currency", unique: true
  end

  create_table "faction_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "faction_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.text "description"
    t.boolean "lawful"
    t.string "alignment"
    t.string "headquarters"
    t.string "founded"
    t.string "leadership"
    t.string "area"
    t.string "focus"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["environment", "version"], name: "index_faction_builds_on_environment_and_version"
    t.index ["faction_id", "environment", "version"], name: "index_faction_builds_on_faction_id_and_environment_and_version", unique: true
    t.index ["faction_id"], name: "index_faction_builds_on_faction_id"
  end

  create_table "faction_ladders", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "faction_build_id", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.integer "ceiling"
    t.jsonb "ranks", default: [], null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["faction_build_id", "position"], name: "index_faction_ladders_on_faction_build_id_and_position", unique: true
  end

  create_table "factions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_ref", null: false
    t.string "sc_key", null: false
    t.string "slug", null: false
    t.string "name"
    t.string "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sc_key"], name: "index_factions_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_factions_on_sc_ref", unique: true
    t.index ["slug"], name: "index_factions_on_slug", unique: true
  end

  create_table "feature_flag_changes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "feature_name", null: false
    t.string "operation", null: false
    t.string "gate_name"
    t.string "thing"
    t.string "state_after", null: false
    t.string "source", null: false
    t.uuid "admin_user_id"
    t.uuid "user_id"
    t.datetime "created_at", null: false
    t.index ["admin_user_id"], name: "index_feature_flag_changes_on_admin_user_id"
    t.index ["feature_name", "created_at"], name: "index_feature_flag_changes_on_feature_name_and_created_at", order: { created_at: :desc }
    t.index ["user_id"], name: "index_feature_flag_changes_on_user_id"
  end

  create_table "feature_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "feature_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "self_service_user", default: false, null: false
    t.boolean "self_service_fleet", default: false, null: false
    t.index ["feature_name"], name: "index_feature_settings_on_feature_name", unique: true
  end

  create_table "feedback_replies", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "feedback_id", null: false
    t.boolean "from_admin", default: false, null: false
    t.uuid "admin_user_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_feedback_replies_on_admin_user_id"
    t.index ["feedback_id"], name: "index_feedback_replies_on_feedback_id"
  end

  create_table "feedbacks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.text "message", null: false
    t.string "feature_name"
    t.string "page_path"
    t.string "aasm_state", default: "open", null: false
    t.uuid "resolved_by_id"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "replies_count", default: 0, null: false
    t.index ["created_at"], name: "index_feedbacks_on_created_at"
    t.index ["feature_name"], name: "index_feedbacks_on_feature_name"
    t.index ["resolved_by_id"], name: "index_feedbacks_on_resolved_by_id"
    t.index ["user_id"], name: "index_feedbacks_on_user_id"
  end

  create_table "fleet_alliances", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "requester_id", null: false
    t.uuid "addressee_id", null: false
    t.string "aasm_state", default: "pending", null: false
    t.datetime "accepted_at"
    t.datetime "declined_at"
    t.datetime "ignored_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "withdrawn_at"
    t.index "LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id)", name: "index_fleet_alliances_on_pair", unique: true
    t.index ["addressee_id"], name: "index_fleet_alliances_on_addressee_id"
    t.index ["addressee_id"], name: "index_fleet_alliances_on_pending_addressee", where: "((aasm_state)::text = 'pending'::text)"
    t.index ["requester_id"], name: "index_fleet_alliances_on_requester_id"
    t.check_constraint "requester_id <> addressee_id", name: "fleet_alliances_not_to_self"
  end

  create_table "fleet_announcements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "author_id"
    t.text "body", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_fleet_announcements_on_author_id"
    t.index ["fleet_id", "created_at"], name: "index_fleet_announcements_on_fleet_id_and_created_at"
  end

  create_table "fleet_award_tracks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "name", null: false
    t.string "catalogue_key"
    t.text "rank", null: false, collation: "C"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "fleet_id, lower((name)::text)", name: "index_fleet_award_tracks_on_fleet_id_and_lower_name", unique: true
    t.index ["fleet_id", "catalogue_key"], name: "index_fleet_award_tracks_on_fleet_id_and_catalogue_key", unique: true, where: "(catalogue_key IS NOT NULL)"
    t.index ["fleet_id", "rank"], name: "index_fleet_award_tracks_on_fleet_id_and_rank", unique: true
  end

  create_table "fleet_awards", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "fleet_award_track_id"
    t.string "kind", null: false
    t.string "name", null: false
    t.text "description"
    t.string "color"
    t.string "symbol"
    t.string "catalogue_key"
    t.string "discord_role_id"
    t.string "rank_group", null: false
    t.text "rank", null: false, collation: "C"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "fleet_id, COALESCE(fleet_award_track_id, '00000000-0000-0000-0000-000000000000'::uuid), lower((name)::text)", name: "index_fleet_awards_on_fleet_track_and_lower_name", unique: true
    t.index ["fleet_award_track_id"], name: "index_fleet_awards_on_fleet_award_track_id"
    t.index ["fleet_id", "catalogue_key"], name: "index_fleet_awards_on_fleet_id_and_catalogue_key", unique: true, where: "(catalogue_key IS NOT NULL)"
    t.index ["rank_group", "rank"], name: "index_fleet_awards_on_rank_group_and_rank", unique: true
  end

  create_table "fleet_contract_assignments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_contract_id", null: false
    t.uuid "user_id", null: false
    t.uuid "approved_by_id"
    t.integer "role", default: 1, null: false
    t.string "aasm_state", default: "requested", null: false
    t.datetime "requested_at"
    t.datetime "accepted_at"
    t.datetime "declined_at"
    t.datetime "withdrawn_at"
    t.datetime "removed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approved_by_id"], name: "index_fleet_contract_assignments_on_approved_by_id"
    t.index ["fleet_contract_id", "aasm_state"], name: "index_fleet_contract_assignments_on_contract_and_state"
    t.index ["fleet_contract_id", "user_id"], name: "idx_on_fleet_contract_id_user_id_cd14b5f8cd", unique: true
    t.index ["fleet_contract_id"], name: "index_fleet_contract_assignments_on_accepted_lead", unique: true, where: "((role = 0) AND ((aasm_state)::text = 'accepted'::text))"
    t.index ["user_id"], name: "index_fleet_contract_assignments_on_user_id"
  end

  create_table "fleet_contract_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_contract_id", null: false
    t.string "name", null: false
    t.integer "category", default: 0, null: false
    t.integer "unit", default: 0, null: false
    t.string "item_type"
    t.uuid "item_id"
    t.decimal "quantity", precision: 16, scale: 3, default: "0.0", null: false
    t.integer "quality"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "quality_match", default: 0, null: false
    t.uuid "crafted_blueprint_id"
    t.jsonb "crafted_qualities"
    t.decimal "reward_rate", precision: 15, scale: 2
    t.index "fleet_contract_id, lower((name)::text), category, unit, COALESCE(crafted_blueprint_id, '00000000-0000-0000-0000-000000000000'::uuid), COALESCE(crafted_qualities, '{}'::jsonb), (\nCASE\n    WHEN (crafted_blueprint_id IS NULL) THEN 0\n    ELSE quality_match\nEND)", name: "index_fleet_contract_items_on_identity", unique: true
    t.index ["crafted_blueprint_id"], name: "index_fleet_contract_items_on_crafted_blueprint_id"
    t.index ["fleet_contract_id", "position"], name: "index_fleet_contract_items_on_fleet_contract_id_and_position"
    t.index ["item_type", "item_id"], name: "index_fleet_contract_items_on_item_type_and_item_id"
    t.check_constraint "quality IS NULL OR quality >= 0 AND quality <= 1000", name: "fleet_contract_items_quality_range"
    t.check_constraint "quantity > 0::numeric", name: "fleet_contract_items_quantity_positive"
    t.check_constraint "reward_rate IS NULL OR reward_rate > 0::numeric", name: "fleet_contract_items_reward_rate_positive"
  end

  create_table "fleet_contracts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "created_by_id"
    t.string "title"
    t.string "slug", null: false
    t.text "description"
    t.integer "kind", default: 0, null: false
    t.uuid "source_fleet_inventory_id"
    t.uuid "destination_fleet_inventory_id"
    t.decimal "reward", precision: 15, scale: 2, default: "0.0", null: false
    t.boolean "reimburse_expenses", default: true, null: false
    t.integer "crew_limit"
    t.datetime "deadline"
    t.string "aasm_state", default: "draft", null: false
    t.datetime "published_at"
    t.datetime "claimed_at"
    t.datetime "fulfilled_at"
    t.datetime "cancelled_at"
    t.datetime "expired_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "cover_image_preset"
    t.integer "visibility", default: 0, null: false
    t.uuid "destination_inventory_id"
    t.datetime "settled_at"
    t.integer "reward_type", default: 0, null: false
    t.uuid "game_mission_id"
    t.index ["created_by_id"], name: "index_fleet_contracts_on_created_by_id"
    t.index ["destination_fleet_inventory_id"], name: "index_fleet_contracts_on_destination_fleet_inventory_id"
    t.index ["destination_inventory_id"], name: "index_fleet_contracts_on_destination_inventory_id"
    t.index ["fleet_id", "aasm_state"], name: "index_fleet_contracts_on_fleet_id_and_aasm_state"
    t.index ["fleet_id", "kind"], name: "index_fleet_contracts_on_fleet_id_and_kind"
    t.index ["fleet_id", "slug"], name: "index_fleet_contracts_on_fleet_id_and_slug", unique: true
    t.index ["game_mission_id"], name: "index_fleet_contracts_on_game_mission_id"
    t.index ["source_fleet_inventory_id"], name: "index_fleet_contracts_on_source_fleet_inventory_id"
    t.check_constraint "(kind = 3) = (game_mission_id IS NOT NULL)", name: "fleet_contracts_game_mission_only_for_mission"
    t.check_constraint "crew_limit IS NULL OR crew_limit > 0", name: "fleet_contracts_crew_limit_positive"
    t.check_constraint "kind <> 3 OR destination_fleet_inventory_id IS NULL AND destination_inventory_id IS NULL AND reward_type <> 1", name: "fleet_contracts_mission_has_no_goods"
    t.check_constraint "kind = 0 AND source_fleet_inventory_id IS NOT NULL OR kind <> 0 AND source_fleet_inventory_id IS NULL", name: "fleet_contracts_source_only_for_transport"
    t.check_constraint "num_nonnulls(destination_fleet_inventory_id, destination_inventory_id) <= 1", name: "fleet_contracts_single_destination"
    t.check_constraint "reward >= 0::numeric", name: "fleet_contracts_reward_not_negative"
    t.check_constraint "reward_type <> 2 OR reward = 0::numeric", name: "fleet_contracts_reward_matches_type"
  end

  create_table "fleet_discord_role_holders", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id", "user_id"], name: "index_fleet_discord_role_holders_on_fleet_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_fleet_discord_role_holders_on_user_id"
  end

  create_table "fleet_event_admins", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_id", null: false
    t.uuid "user_id", null: false
    t.string "role", default: "admin", null: false
    t.uuid "granted_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_event_id", "user_id"], name: "index_fleet_event_admins_on_fleet_event_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_fleet_event_admins_on_user_id"
  end

  create_table "fleet_event_occurrence_states", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_id", null: false
    t.date "occurrence_date", null: false
    t.string "status"
    t.datetime "locked_at"
    t.datetime "starting_soon_notified_at"
    t.datetime "cancelled_at"
    t.text "cancelled_reason"
    t.string "discord_event_id"
    t.datetime "discord_synced_at"
    t.string "title"
    t.text "description"
    t.text "briefing"
    t.string "location"
    t.string "meetup_location"
    t.string "scenario"
    t.string "cover_image_preset"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "location_id"
    t.uuid "meetup_location_id"
    t.index ["fleet_event_id", "occurrence_date"], name: "idx_fleet_event_occurrence_states_on_event_and_date", unique: true
    t.index ["location_id"], name: "index_fleet_event_occurrence_states_on_location_id"
    t.index ["meetup_location_id"], name: "index_fleet_event_occurrence_states_on_meetup_location_id"
  end

  create_table "fleet_event_ship_models", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_ship_id", null: false
    t.uuid "model_id", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_event_ship_id", "model_id"], name: "index_fleet_event_ship_models_on_ship_and_model", unique: true
    t.index ["fleet_event_ship_id", "position"], name: "index_fleet_event_ship_models_on_ship_and_position"
    t.index ["model_id"], name: "index_fleet_event_ship_models_on_model_id"
  end

  create_table "fleet_event_ships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_team_id", null: false
    t.uuid "source_ship_id"
    t.uuid "model_id"
    t.string "title"
    t.text "description"
    t.string "classification"
    t.string "min_size"
    t.string "max_size"
    t.integer "min_crew"
    t.decimal "min_cargo"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "foci", default: [], null: false, array: true
    t.uuid "vehicle_id"
    t.datetime "owner_notified_at"
    t.index ["fleet_event_team_id", "position"], name: "index_fleet_event_ships_on_fleet_event_team_id_and_position"
    t.index ["model_id"], name: "index_fleet_event_ships_on_model_id"
    t.index ["vehicle_id"], name: "index_fleet_event_ships_on_vehicle_id"
  end

  create_table "fleet_event_signups", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_slot_id"
    t.uuid "fleet_membership_id", null: false
    t.uuid "vehicle_id"
    t.string "status", default: "confirmed", null: false
    t.text "notes"
    t.datetime "confirmed_at"
    t.datetime "withdrawn_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_event_id", null: false
    t.date "occurrence_date"
    t.boolean "team_seat", default: false, null: false
    t.index ["fleet_event_id", "occurrence_date", "fleet_membership_id"], name: "idx_fleet_event_signups_on_event_and_occurrence_and_member"
    t.index ["fleet_event_id", "occurrence_date", "fleet_membership_id"], name: "index_fleet_event_signups_unique_active_per_event", unique: true, where: "(((status)::text <> 'withdrawn'::text) AND (NOT team_seat))", nulls_not_distinct: true
    t.index ["fleet_event_id", "occurrence_date", "fleet_membership_id"], name: "index_fleet_event_signups_unique_active_team_seat_per_event", unique: true, where: "(((status)::text <> 'withdrawn'::text) AND team_seat)", nulls_not_distinct: true
    t.index ["fleet_event_slot_id", "occurrence_date"], name: "index_fleet_event_signups_unique_active_per_slot", unique: true, where: "((fleet_event_slot_id IS NOT NULL) AND ((status)::text <> 'withdrawn'::text))", nulls_not_distinct: true
    t.index ["fleet_event_slot_id"], name: "index_fleet_event_signups_on_fleet_event_slot_id"
    t.index ["fleet_membership_id"], name: "index_fleet_event_signups_on_fleet_membership_id"
  end

  create_table "fleet_event_slot_candidates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_slot_id", null: false
    t.uuid "fleet_squadron_membership_id"
    t.uuid "vehicle_id"
    t.integer "position", default: 0, null: false
    t.datetime "passed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_membership_id"
    t.index ["fleet_event_slot_id", "fleet_membership_id"], name: "index_fleet_event_slot_candidates_on_slot_and_fleet_membership", unique: true
    t.index ["fleet_event_slot_id", "fleet_squadron_membership_id"], name: "index_fleet_event_slot_candidates_on_slot_and_membership", unique: true
    t.index ["fleet_membership_id"], name: "index_fleet_event_slot_candidates_on_fleet_membership_id"
    t.index ["fleet_squadron_membership_id"], name: "idx_on_fleet_squadron_membership_id_345303f1c7"
    t.index ["vehicle_id"], name: "index_fleet_event_slot_candidates_on_vehicle_id"
    t.check_constraint "num_nonnulls(fleet_squadron_membership_id, fleet_membership_id) = 1", name: "fleet_event_slot_candidates_one_member"
  end

  create_table "fleet_event_slot_required_awards", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_slot_id", null: false
    t.uuid "fleet_award_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_award_id"], name: "index_fleet_event_slot_required_awards_on_fleet_award_id"
    t.index ["fleet_event_slot_id", "fleet_award_id"], name: "index_fleet_event_slot_required_awards_uniqueness", unique: true
  end

  create_table "fleet_event_slots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "slottable_type", null: false
    t.uuid "slottable_id", null: false
    t.uuid "source_slot_id"
    t.uuid "model_position_id"
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "signup_approval"
    t.boolean "lead", default: false, null: false
    t.string "role"
    t.index ["model_position_id"], name: "index_fleet_event_slots_on_model_position_id"
    t.index ["slottable_type", "slottable_id", "position"], name: "index_fleet_event_slots_on_slottable_and_position"
    t.index ["slottable_type", "slottable_id"], name: "index_fleet_event_slots_one_lead_per_slottable", unique: true, where: "lead"
  end

  create_table "fleet_event_teams", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_event_id", null: false
    t.uuid "source_team_id"
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_squadron_id"
    t.uuid "source_flight_id"
    t.uuid "source_task_force_id"
    t.index ["fleet_event_id", "position"], name: "index_fleet_event_teams_on_fleet_event_id_and_position"
    t.index ["fleet_squadron_id"], name: "index_fleet_event_teams_on_fleet_squadron_id"
    t.index ["source_flight_id"], name: "index_fleet_event_teams_on_source_flight_id"
    t.index ["source_task_force_id"], name: "index_fleet_event_teams_on_source_task_force_id"
  end

  create_table "fleet_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "mission_id"
    t.uuid "created_by_id", null: false
    t.string "title", null: false
    t.text "description"
    t.text "briefing"
    t.string "slug", null: false
    t.string "status", default: "draft", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.string "timezone", default: "UTC", null: false
    t.string "location"
    t.string "meetup_location"
    t.string "visibility", default: "members", null: false
    t.integer "category", default: 0, null: false
    t.string "scenario"
    t.string "cover_image_preset"
    t.integer "max_attendees"
    t.boolean "auto_lock_enabled", default: true, null: false
    t.integer "auto_lock_minutes_before", default: 60, null: false
    t.text "cancelled_reason"
    t.datetime "starting_soon_notified_at"
    t.uuid "external_uid", null: false
    t.string "discord_event_id"
    t.string "discord_message_id"
    t.datetime "discord_synced_at"
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "signup_approval", default: "direct", null: false
    t.boolean "recurring", default: false, null: false
    t.string "recurrence_interval"
    t.date "recurrence_until"
    t.integer "recurrence_count"
    t.date "excluded_dates", default: [], null: false, array: true
    t.datetime "open_at"
    t.datetime "locked_at"
    t.datetime "active_at"
    t.datetime "completed_at"
    t.datetime "cancelled_at"
    t.datetime "published_at"
    t.integer "recurrence_every", default: 1, null: false
    t.integer "recurrence_weekdays", default: [], null: false, array: true
    t.uuid "split_from_id"
    t.uuid "location_id"
    t.uuid "meetup_location_id"
    t.boolean "task_force_owners_attend", default: true, null: false
    t.string "discord_publish_ping", default: "fleet", null: false
    t.string "discord_publish_ping_role_id"
    t.string "discord_reminder_ping", default: "fleet", null: false
    t.string "discord_reminder_ping_role_id"
    t.index ["external_uid"], name: "index_fleet_events_on_external_uid", unique: true
    t.index ["fleet_id", "recurring"], name: "index_fleet_events_on_fleet_id_and_recurring"
    t.index ["fleet_id", "slug"], name: "index_fleet_events_on_fleet_id_and_slug", unique: true
    t.index ["fleet_id", "starts_at"], name: "index_fleet_events_on_fleet_id_and_starts_at"
    t.index ["fleet_id", "status"], name: "index_fleet_events_on_fleet_id_and_status"
    t.index ["location_id"], name: "index_fleet_events_on_location_id"
    t.index ["meetup_location_id"], name: "index_fleet_events_on_meetup_location_id"
    t.index ["mission_id"], name: "index_fleet_events_on_mission_id"
    t.index ["split_from_id"], name: "index_fleet_events_on_split_from_id"
  end

  create_table "fleet_fid_claims", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "claimant_id", null: false
    t.uuid "holder_id"
    t.uuid "created_by"
    t.string "fid", null: false
    t.string "state", default: "open", null: false
    t.string "cancel_reason"
    t.datetime "ends_at", null: false
    t.datetime "completed_at"
    t.datetime "cancelled_at"
    t.string "holder_previous_fid"
    t.string "holder_new_fid"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["claimant_id"], name: "index_fleet_fid_claims_on_claimant_id"
    t.index ["fid"], name: "index_fleet_fid_claims_on_open_fid", unique: true, where: "((state)::text = 'open'::text)"
    t.index ["holder_id"], name: "index_fleet_fid_claims_on_holder_id"
    t.index ["state", "ends_at"], name: "index_fleet_fid_claims_on_state_and_ends_at"
  end

  create_table "fleet_handbook_pages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "author_id"
    t.string "title", null: false
    t.text "body"
    t.text "rank", null: false, collation: "C"
    t.uuid "min_fleet_role_id"
    t.uuid "min_fleet_award_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_fleet_handbook_pages_on_author_id"
    t.index ["fleet_id", "rank"], name: "index_fleet_handbook_pages_on_fleet_id_and_rank", unique: true
    t.index ["min_fleet_award_id"], name: "index_fleet_handbook_pages_on_min_fleet_award_id"
    t.index ["min_fleet_role_id"], name: "index_fleet_handbook_pages_on_min_fleet_role_id"
    t.check_constraint "min_fleet_role_id IS NULL OR min_fleet_award_id IS NULL", name: "fleet_handbook_pages_one_restriction"
  end

  create_table "fleet_inventories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.uuid "managed_by"
    t.integer "visibility", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "location"
    t.string "image_preset"
    t.uuid "location_id"
    t.integer "capacity_scu"
    t.decimal "dimension_x", precision: 8, scale: 2
    t.decimal "dimension_y", precision: 8, scale: 2
    t.decimal "dimension_z", precision: 8, scale: 2
    t.index "fleet_id, lower((name)::text)", name: "index_fleet_inventories_on_fleet_id_and_lower_name", unique: true
    t.index ["fleet_id", "managed_by"], name: "index_fleet_inventories_on_fleet_id_and_managed_by"
    t.index ["fleet_id", "slug"], name: "index_fleet_inventories_on_fleet_id_and_slug", unique: true
    t.index ["location_id"], name: "index_fleet_inventories_on_location_id"
  end

  create_table "fleet_inventory_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_inventory_id", null: false
    t.string "item_type"
    t.uuid "item_id"
    t.string "name", null: false
    t.integer "category", default: 0, null: false
    t.decimal "quantity", precision: 16, scale: 3, default: "0.0", null: false
    t.integer "unit", default: 0, null: false
    t.text "notes"
    t.uuid "added_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "entry_type", default: 0, null: false
    t.uuid "member_id"
    t.integer "quality", default: 0
    t.uuid "fleet_inventory_position_id", null: false
    t.uuid "inventory_transfer_id"
    t.uuid "crafted_blueprint_id"
    t.jsonb "crafted_qualities"
    t.uuid "holder_id"
    t.uuid "fleet_contract_id"
    t.uuid "fleet_contract_contributor_id"
    t.index ["crafted_blueprint_id"], name: "index_fleet_inventory_items_on_crafted_blueprint_id"
    t.index ["fleet_contract_contributor_id"], name: "index_fleet_inventory_items_on_fleet_contract_contributor_id", where: "(fleet_contract_contributor_id IS NOT NULL)"
    t.index ["fleet_contract_id"], name: "index_fleet_inventory_items_on_fleet_contract_id", where: "(fleet_contract_id IS NOT NULL)"
    t.index ["fleet_inventory_id"], name: "index_fleet_inventory_items_on_fleet_inventory_id"
    t.index ["fleet_inventory_position_id"], name: "index_fleet_inventory_items_on_fleet_inventory_position_id"
    t.index ["holder_id"], name: "index_fleet_inventory_items_on_holder_id"
    t.index ["inventory_transfer_id"], name: "index_fleet_inventory_items_on_inventory_transfer_id"
    t.index ["member_id"], name: "index_fleet_inventory_items_on_member_id"
  end

  create_table "fleet_inventory_positions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_inventory_id", null: false
    t.string "name", null: false
    t.integer "category", default: 0, null: false
    t.integer "unit", default: 0, null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "placements", default: [], null: false
    t.index ["fleet_inventory_id", "name", "category", "unit"], name: "index_fleet_inventory_positions_on_inventory_and_identity", unique: true
    t.index ["fleet_inventory_id", "slug"], name: "index_fleet_inventory_positions_on_inventory_and_slug", unique: true
  end

  create_table "fleet_invite_urls", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id"
    t.uuid "user_id"
    t.string "token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "expires_after", precision: nil
    t.integer "limit"
    t.integer "usage_count", default: 0, null: false
    t.index ["token"], name: "index_fleet_invite_urls_on_token", unique: true
  end

  create_table "fleet_membership_awards", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_membership_id", null: false
    t.uuid "fleet_award_id", null: false
    t.uuid "fleet_award_track_id"
    t.uuid "awarded_by_id"
    t.text "note"
    t.datetime "awarded_at", null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_award_id"], name: "index_fleet_membership_awards_on_fleet_award_id"
    t.index ["fleet_membership_id", "fleet_award_track_id"], name: "index_fleet_membership_awards_one_step_per_track", unique: true, where: "(fleet_award_track_id IS NOT NULL)"
    t.index ["fleet_membership_id"], name: "index_fleet_membership_awards_on_fleet_membership_id"
  end

  create_table "fleet_memberships", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id"
    t.uuid "user_id"
    t.datetime "accepted_at", precision: nil
    t.datetime "declined_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "primary", default: false
    t.boolean "hide_ships", default: false
    t.integer "ships_filter", default: 0
    t.uuid "hangar_group_id"
    t.uuid "invited_by"
    t.string "aasm_state"
    t.datetime "invited_at", precision: nil
    t.datetime "requested_at", precision: nil
    t.string "used_invite_token"
    t.uuid "fleet_role_id"
    t.boolean "verified", default: false, null: false
    t.datetime "discarded_at"
    t.string "nickname"
    t.integer "blueprints_filter", default: 0, null: false
    t.string "discord_request_channel_id"
    t.string "discord_request_message_id"
    t.boolean "discord_role_granted", default: false, null: false
    t.datetime "verification_reminded_at"
    t.index ["discarded_at"], name: "index_fleet_memberships_on_discarded_at"
    t.index ["fleet_id"], name: "index_fleet_memberships_on_fleet_id_accepted", where: "(((aasm_state)::text = 'accepted'::text) AND (discarded_at IS NULL))"
    t.index ["fleet_role_id"], name: "index_fleet_memberships_on_fleet_role_id"
    t.index ["user_id", "fleet_id"], name: "index_fleet_memberships_on_user_id_and_fleet_id", unique: true, where: "(discarded_at IS NULL)"
  end

  create_table "fleet_notification_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.text "enabled_in_app_events", default: "---\n- fleet_event.published\n- fleet_event.locked\n- fleet_event.starting_soon\n- fleet_event.cancelled\n- fleet_event_signup.created\n- fleet_event_signup.withdrawn"
    t.text "discord_webhook_url"
    t.string "discord_guild_id"
    t.string "discord_channel_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "discord_member_role_id"
    t.string "discord_announcement_channel_id"
    t.integer "discord_digest_weekday"
    t.string "discord_digest_time"
    t.datetime "discord_digest_sent_at"
    t.string "discord_officers_channel_id"
    t.string "discord_digest_timezone"
    t.string "discord_join_role_id"
    t.datetime "discord_join_role_swept_at"
    t.string "discord_publish_ping_role_id"
    t.string "discord_reminder_ping_role_id"
    t.boolean "discord_event_threads", default: false, null: false
    t.string "discord_public_channel_id"
    t.index ["discord_digest_weekday"], name: "index_fleet_notification_settings_on_discord_digest_weekday", where: "(discord_digest_weekday IS NOT NULL)"
    t.index ["discord_guild_id"], name: "index_fleet_notification_settings_on_discord_guild_id"
    t.index ["fleet_id"], name: "index_fleet_notification_settings_on_fleet_id", unique: true
  end

  create_table "fleet_roles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.string "slug"
    t.text "rank", collation: "C"
    t.text "resource_access"
    t.uuid "fleet_id", null: false
    t.boolean "permanent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "discord_role_id"
    t.boolean "new_member_default", default: false, null: false
    t.index ["fleet_id", "rank"], name: "index_fleet_roles_on_fleet_id_and_rank", unique: true
    t.index ["fleet_id"], name: "index_fleet_roles_on_one_default_per_fleet", unique: true, where: "new_member_default"
  end

  create_table "fleet_shopping_list_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_shopping_list_id", null: false
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_shopping_list_id", "item_type", "item_id"], name: "index_fleet_shopping_list_items_uniqueness", unique: true
    t.index ["item_type", "item_id"], name: "index_fleet_shopping_list_items_on_item_type_and_item_id"
  end

  create_table "fleet_shopping_lists", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "visibility", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "fleet_id, lower((name)::text)", name: "index_fleet_shopping_lists_on_fleet_id_and_lower_name", unique: true
  end

  create_table "fleet_squadron_assignments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_id", null: false
    t.string "assignable_type", null: false
    t.uuid "assignable_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignable_type", "assignable_id"], name: "index_fleet_squadron_assignments_on_assignable"
    t.index ["fleet_squadron_id", "assignable_type", "assignable_id"], name: "index_fleet_squadron_assignments_uniqueness", unique: true
    t.index ["fleet_squadron_id"], name: "index_fleet_squadron_assignments_on_fleet_squadron_id"
  end

  create_table "fleet_squadron_flights", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_id", null: false
    t.string "name", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "short_description"
    t.index ["fleet_squadron_id"], name: "index_fleet_squadron_flights_on_fleet_squadron_id"
  end

  create_table "fleet_squadron_membership_vehicles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_membership_id", null: false
    t.uuid "vehicle_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_squadron_membership_id", "vehicle_id"], name: "index_squadron_membership_vehicles_on_membership_and_vehicle", unique: true
    t.index ["vehicle_id"], name: "index_fleet_squadron_membership_vehicles_on_vehicle_id"
  end

  create_table "fleet_squadron_memberships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_id", null: false
    t.uuid "fleet_membership_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_squadron_role_id", null: false
    t.integer "ships_filter", default: 0, null: false
    t.uuid "hangar_group_id"
    t.index ["fleet_membership_id"], name: "index_fleet_squadron_memberships_on_fleet_membership_id"
    t.index ["fleet_squadron_id", "fleet_membership_id"], name: "index_fleet_squadron_memberships_on_squadron_and_membership", unique: true
    t.index ["fleet_squadron_role_id"], name: "index_fleet_squadron_memberships_on_fleet_squadron_role_id"
    t.index ["hangar_group_id"], name: "index_fleet_squadron_memberships_on_hangar_group_id"
  end

  create_table "fleet_squadron_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_id", null: false
    t.uuid "fleet_membership_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_membership_id"], name: "index_fleet_squadron_requests_on_fleet_membership_id"
    t.index ["fleet_squadron_id", "fleet_membership_id"], name: "index_fleet_squadron_requests_on_squadron_and_membership", unique: true
  end

  create_table "fleet_squadron_roles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.boolean "default_rank", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id", "key"], name: "index_fleet_squadron_roles_on_fleet_id_and_key", unique: true
    t.index ["fleet_id"], name: "index_fleet_squadron_roles_on_one_default_per_fleet", unique: true, where: "default_rank"
  end

  create_table "fleet_squadron_ship_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_squadron_membership_id", null: false
    t.uuid "vehicle_id", null: false
    t.uuid "requested_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_squadron_membership_id", "vehicle_id"], name: "index_squadron_ship_requests_on_membership_and_vehicle", unique: true
    t.index ["requested_by_id"], name: "index_fleet_squadron_ship_requests_on_requested_by_id"
    t.index ["vehicle_id"], name: "index_fleet_squadron_ship_requests_on_vehicle_id"
  end

  create_table "fleet_squadrons", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.text "short_description"
    t.string "color"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.text "rank", null: false, collation: "C"
    t.boolean "team", default: false, null: false
    t.string "discord_channel_id"
    t.boolean "flights_enabled", default: false, null: false
    t.string "classifications", default: [], null: false, array: true
    t.string "foci", default: [], null: false, array: true
    t.index "fleet_id, lower((name)::text)", name: "index_fleet_squadrons_on_fleet_id_and_lower_name", unique: true
    t.index ["fleet_id", "rank"], name: "index_fleet_squadrons_on_fleet_id_and_rank", unique: true
    t.index ["fleet_id", "slug"], name: "index_fleet_squadrons_on_fleet_id_and_slug", unique: true
  end

  create_table "fleet_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.date "started_at", null: false
    t.date "ended_at"
    t.string "granted_via", default: "manual", null: false
    t.uuid "supporter_contribution_id"
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id", "started_at", "ended_at"], name: "idx_on_fleet_id_started_at_ended_at_8e188918c2"
    t.index ["fleet_id"], name: "index_fleet_subscriptions_on_active_fleet", unique: true, where: "(ended_at IS NULL)"
    t.index ["supporter_contribution_id"], name: "index_fleet_subscriptions_on_supporter_contribution_id", where: "(supporter_contribution_id IS NOT NULL)"
  end

  create_table "fleet_task_force_vehicles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_task_force_id", null: false
    t.uuid "fleet_id", null: false
    t.uuid "vehicle_id", null: false
    t.uuid "requested_by_id"
    t.string "status", default: "requested", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "readiness", default: "ready", null: false
    t.index ["fleet_id", "vehicle_id"], name: "index_fleet_task_force_vehicles_on_fleet_id_and_vehicle_id", unique: true
    t.index ["fleet_task_force_id"], name: "index_fleet_task_force_vehicles_on_fleet_task_force_id"
    t.index ["requested_by_id"], name: "index_fleet_task_force_vehicles_on_requested_by_id"
    t.index ["vehicle_id"], name: "index_fleet_task_force_vehicles_on_vehicle_id"
  end

  create_table "fleet_task_forces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.text "short_description"
    t.text "description"
    t.uuid "home_location_id"
    t.text "rank", null: false, collation: "C"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "fleet_id, lower((name)::text)", name: "index_fleet_task_forces_on_fleet_id_and_lower_name", unique: true
    t.index ["fleet_id", "rank"], name: "index_fleet_task_forces_on_fleet_id_and_rank", unique: true
    t.index ["fleet_id", "slug"], name: "index_fleet_task_forces_on_fleet_id_and_slug", unique: true
    t.index ["home_location_id"], name: "index_fleet_task_forces_on_home_location_id"
  end

  create_table "fleet_vehicles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vehicle_id", null: false
    t.uuid "fleet_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id", "vehicle_id"], name: "index_fleet_vehicles_on_fleet_id_and_vehicle_id", unique: true
    t.index ["vehicle_id"], name: "index_fleet_vehicles_on_vehicle_id"
  end

  create_table "fleetchart_layouts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.jsonb "placements", default: [], null: false
    t.boolean "colored", default: true, null: false
    t.string "share_token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "catalogue_placements", default: [], null: false
    t.string "background", default: "dark", null: false
    t.index ["share_token"], name: "index_fleetchart_layouts_on_share_token", unique: true
    t.index ["user_id", "name"], name: "index_fleetchart_layouts_on_user_id_and_name", unique: true
  end

  create_table "fleets", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "fid"
    t.string "slug"
    t.string "sid"
    t.uuid "created_by"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "name"
    t.string "discord"
    t.string "rsi_sid"
    t.string "twitch"
    t.string "youtube"
    t.string "ts"
    t.string "homepage"
    t.boolean "public_fleet", default: false
    t.text "description"
    t.boolean "public_fleet_stats", default: false
    t.string "normalized_fid"
    t.datetime "discarded_at"
    t.string "default_timezone", default: "UTC", null: false
    t.string "calendar_feed_token"
    t.integer "inventory_transfer_policy", default: 0, null: false
    t.datetime "transfers_blocked_at"
    t.text "transfers_blocked_reason"
    t.boolean "allies_fleet", default: false, null: false
    t.boolean "allies_fleet_stats", default: false, null: false
    t.boolean "allies_fleet_members", default: false, null: false
    t.boolean "squadrons_enabled", default: false, null: false
    t.string "rsi_verification_token"
    t.string "rsi_verification_status"
    t.datetime "rsi_verification_checked_at"
    t.datetime "rsi_verified_at"
    t.string "rsi_verified_sid"
    t.boolean "listed"
    t.string "alignment"
    t.string "primary_activity"
    t.string "secondary_activity"
    t.string "language"
    t.string "commitment"
    t.boolean "roleplay"
    t.boolean "recruiting"
    t.datetime "rsi_synced_at"
    t.datetime "rsi_sync_attempted_at"
    t.string "headquarters"
    t.uuid "headquarters_location_id"
    t.integer "rsi_member_count"
    t.boolean "personal_contracts_enabled", default: true, null: false
    t.boolean "public_awards", default: false, null: false
    t.index ["calendar_feed_token"], name: "index_fleets_on_calendar_feed_token", unique: true
    t.index ["discarded_at"], name: "index_fleets_on_discarded_at"
    t.index ["fid"], name: "index_fleets_on_fid", unique: true, where: "(discarded_at IS NULL)"
    t.index ["headquarters_location_id"], name: "index_fleets_on_headquarters_location_id"
    t.index ["rsi_verified_sid"], name: "index_fleets_on_rsi_verified_sid", unique: true, where: "(discarded_at IS NULL)"
  end

  create_table "flipper_features", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.string "feature_key", null: false
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "friendships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "requester_id", null: false
    t.uuid "addressee_id", null: false
    t.string "aasm_state", default: "pending", null: false
    t.datetime "accepted_at"
    t.datetime "declined_at"
    t.datetime "ignored_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "withdrawn_at"
    t.index "LEAST(requester_id, addressee_id), GREATEST(requester_id, addressee_id)", name: "index_friendships_on_pair", unique: true
    t.index ["addressee_id"], name: "index_friendships_on_addressee_id"
    t.index ["addressee_id"], name: "index_friendships_on_pending_addressee", where: "((aasm_state)::text = 'pending'::text)"
    t.index ["requester_id"], name: "index_friendships_on_requester_id"
    t.check_constraint "requester_id <> addressee_id", name: "friendships_not_to_self"
  end

  create_table "funding_goals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "amount_cents", null: false
    t.string "currency", default: "EUR", null: false
    t.date "effective_from", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title"
    t.text "description"
    t.date "ended_at"
    t.index ["effective_from"], name: "index_funding_goals_on_effective_from"
    t.index ["ended_at"], name: "index_funding_goals_on_ended_at"
  end

  create_table "game_events", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.string "location"
    t.string "url"
    t.integer "category", default: 0, null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at"
    t.boolean "published", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["published"], name: "index_game_events_on_published"
    t.index ["starts_at"], name: "index_game_events_on_starts_at"
  end

  create_table "game_mission_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "game_mission_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "kind"
    t.string "name"
    t.text "description"
    t.string "generator_key"
    t.string "debug_name"
    t.string "org_ref"
    t.string "org_key"
    t.string "org_name"
    t.boolean "org_lawful"
    t.string "alignment"
    t.string "min_standing"
    t.string "max_standing"
    t.boolean "released", default: true, null: false
    t.string "difficulty_profile"
    t.integer "difficulty_mechanical_skill"
    t.integer "difficulty_mental_load"
    t.integer "difficulty_risk_of_loss"
    t.integer "difficulty_game_knowledge"
    t.text "reward_kinds", default: [], null: false, array: true
    t.text "blueprint_pool_refs", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "location_kind"
    t.boolean "needs_landing", default: false, null: false
    t.integer "buy_in"
    t.decimal "time_to_complete", precision: 8, scale: 2
    t.integer "max_instances_per_player"
    t.decimal "respawn_time", precision: 8, scale: 2
    t.decimal "respawn_variation", precision: 8, scale: 2
    t.jsonb "placeholder_values"
    t.index ["blueprint_pool_refs"], name: "index_game_mission_builds_on_blueprint_pool_refs", using: :gin
    t.index ["environment", "name"], name: "index_game_mission_builds_on_environment_and_name"
    t.index ["environment", "org_name"], name: "index_game_mission_builds_on_environment_and_org_name"
    t.index ["environment", "version"], name: "index_game_mission_builds_on_environment_and_version"
    t.index ["game_mission_id", "environment", "version"], name: "index_game_mission_builds_on_mission_and_build", unique: true
    t.index ["game_mission_id"], name: "index_game_mission_builds_on_game_mission_id"
    t.index ["reward_kinds"], name: "index_game_mission_builds_on_reward_kinds", using: :gin
  end

  create_table "game_mission_hand_ins", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "game_mission_build_id", null: false
    t.string "kind", null: false
    t.string "ref", null: false
    t.string "name"
    t.integer "amount", null: false
    t.integer "max"
    t.integer "option"
    t.string "catalogue_item_type"
    t.uuid "catalogue_item_id"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_mission_build_id", "position"], name: "index_game_mission_hand_ins_on_build_and_position", unique: true
    t.index ["game_mission_build_id"], name: "index_game_mission_hand_ins_on_build"
  end

  create_table "game_mission_locations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "game_mission_id", null: false
    t.uuid "location_id", null: false
    t.string "source", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_mission_id", "location_id", "source"], name: "index_game_mission_locations_uniqueness", unique: true
    t.index ["game_mission_id"], name: "index_game_mission_locations_on_game_mission_id"
    t.index ["location_id"], name: "index_game_mission_locations_on_location_id"
  end

  create_table "game_mission_prerequisites", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "game_mission_build_id", null: false
    t.string "kind", null: false
    t.integer "min"
    t.integer "max"
    t.string "org_key"
    t.string "org_name"
    t.string "min_standing"
    t.string "max_standing"
    t.boolean "excluded", default: false, null: false
    t.integer "count"
    t.text "mission_refs", default: [], null: false, array: true
    t.boolean "includes_self", default: false, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["game_mission_build_id", "position"], name: "index_game_mission_prerequisites_on_build_and_position", unique: true
    t.index ["game_mission_build_id"], name: "index_game_mission_prerequisites_on_build"
  end

  create_table "game_mission_rewards", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "game_mission_build_id", null: false
    t.string "kind", null: false
    t.integer "amount"
    t.integer "max"
    t.string "currency"
    t.string "org_key"
    t.string "org_name"
    t.string "entity_class"
    t.decimal "weight", precision: 8, scale: 3
    t.string "badge"
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "entity_name"
    t.string "catalogue_item_type"
    t.uuid "catalogue_item_id"
    t.string "ladder_key"
    t.string "ladder_name"
    t.string "outcome"
    t.index ["game_mission_build_id", "position"], name: "index_game_mission_rewards_on_build_and_position", unique: true
    t.index ["game_mission_build_id"], name: "index_game_mission_rewards_on_build"
    t.index ["kind"], name: "index_game_mission_rewards_on_kind"
  end

  create_table "game_missions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_ref", null: false
    t.string "sc_key", null: false
    t.string "slug", null: false
    t.string "name"
    t.text "description"
    t.string "kind"
    t.string "generator_key"
    t.string "debug_name"
    t.string "org_ref"
    t.string "org_key"
    t.string "org_name"
    t.boolean "org_lawful"
    t.string "alignment"
    t.string "min_standing"
    t.string "max_standing"
    t.boolean "released", default: true, null: false
    t.string "difficulty_profile"
    t.integer "difficulty_mechanical_skill"
    t.integer "difficulty_mental_load"
    t.integer "difficulty_risk_of_loss"
    t.integer "difficulty_game_knowledge"
    t.text "reward_kinds", default: [], null: false, array: true
    t.text "blueprint_pool_refs", default: [], null: false, array: true
    t.string "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "location_kind"
    t.boolean "needs_landing", default: false, null: false
    t.integer "buy_in"
    t.decimal "time_to_complete", precision: 8, scale: 2
    t.integer "max_instances_per_player"
    t.decimal "respawn_time", precision: 8, scale: 2
    t.decimal "respawn_variation", precision: 8, scale: 2
    t.jsonb "placeholder_values"
    t.index ["org_name"], name: "index_game_missions_on_org_name"
    t.index ["sc_key"], name: "index_game_missions_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_game_missions_on_sc_ref", unique: true
    t.index ["slug"], name: "index_game_missions_on_slug", unique: true
    t.index ["version"], name: "index_game_missions_on_version"
  end

  create_table "github_issue_logs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "task_type", null: false
    t.string "content_digest", null: false
    t.integer "issue_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "report_key", null: false
    t.index ["report_key"], name: "index_github_issue_logs_on_report_key"
    t.index ["task_type"], name: "index_github_issue_logs_on_task_type"
  end

  create_table "hangar_groups", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.string "slug"
    t.string "color"
    t.uuid "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "sort"
    t.boolean "public", default: false
    t.index ["user_id", "name"], name: "index_hangar_groups_on_user_id_and_name", unique: true
  end

  create_table "hangar_plan_acquisitions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_id", null: false
    t.uuid "hangar_plan_candidate_id"
    t.string "start_kind", null: false
    t.uuid "source_vehicle_id"
    t.uuid "buyback_pledge_id"
    t.uuid "start_model_id"
    t.decimal "price_override", precision: 15, scale: 2
    t.decimal "price_snapshot", precision: 15, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "uses_buyback_token", default: true, null: false
    t.uuid "hangar_plan_slot_id"
    t.uuid "bundled_with_id"
    t.index ["bundled_with_id"], name: "index_hangar_plan_acquisitions_on_bundled_with_id"
    t.index ["hangar_plan_candidate_id"], name: "index_hangar_plan_acquisitions_on_hangar_plan_candidate_id"
    t.index ["hangar_plan_id", "buyback_pledge_id"], name: "index_hangar_plan_acquisitions_on_plan_and_buyback", unique: true, where: "(buyback_pledge_id IS NOT NULL)"
    t.index ["hangar_plan_id", "source_vehicle_id"], name: "index_hangar_plan_acquisitions_on_plan_and_vehicle", unique: true, where: "(source_vehicle_id IS NOT NULL)"
    t.index ["hangar_plan_slot_id"], name: "index_hangar_plan_acquisitions_on_hangar_plan_slot_id"
    t.check_constraint "num_nonnulls(hangar_plan_candidate_id, hangar_plan_slot_id) = 1", name: "hangar_plan_acquisitions_held_by_one"
  end

  create_table "hangar_plan_candidates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_slot_id", null: false
    t.uuid "model_id", null: false
    t.uuid "model_paint_id"
    t.uuid "model_module_ids", default: [], null: false, array: true
    t.uuid "model_upgrade_ids", default: [], null: false, array: true
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hangar_plan_slot_id"], name: "index_hangar_plan_candidates_on_hangar_plan_slot_id"
    t.index ["model_id"], name: "index_hangar_plan_candidates_on_model_id"
  end

  create_table "hangar_plan_melts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_id", null: false
    t.uuid "vehicle_id", null: false
    t.uuid "model_id", null: false
    t.decimal "value_override", precision: 15, scale: 2
    t.decimal "value_snapshot", precision: 15, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hangar_plan_id", "vehicle_id"], name: "index_hangar_plan_melts_on_hangar_plan_id_and_vehicle_id", unique: true
  end

  create_table "hangar_plan_slots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_id", null: false
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.jsonb "filters", default: {}, null: false
    t.index ["hangar_plan_id"], name: "index_hangar_plan_slots_on_hangar_plan_id"
  end

  create_table "hangar_plan_upgrade_steps", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_id", null: false
    t.uuid "hangar_plan_acquisition_id", null: false
    t.string "source_kind", null: false
    t.uuid "from_model_id", null: false
    t.uuid "to_model_id", null: false
    t.uuid "hangar_pledge_item_id"
    t.uuid "buyback_pledge_id"
    t.integer "position", default: 0, null: false
    t.decimal "price_override", precision: 15, scale: 2
    t.decimal "price_snapshot", precision: 15, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "uses_buyback_token", default: true, null: false
    t.index ["hangar_plan_acquisition_id"], name: "index_hangar_plan_upgrade_steps_on_hangar_plan_acquisition_id"
    t.index ["hangar_plan_id", "buyback_pledge_id"], name: "index_hangar_plan_upgrade_steps_on_plan_and_buyback", unique: true, where: "(buyback_pledge_id IS NOT NULL)"
  end

  create_table "hangar_plan_vehicle_marks", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_plan_id", null: false
    t.uuid "vehicle_id", null: false
    t.uuid "model_id", null: false
    t.string "mark", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hangar_plan_id", "vehicle_id"], name: "index_hangar_plan_vehicle_marks_on_plan_and_vehicle", unique: true
  end

  create_table "hangar_plans", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.text "description"
    t.datetime "based_on_at", null: false
    t.decimal "starting_credit", precision: 15, scale: 2
    t.string "share_token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "buyback_tokens"
    t.decimal "vat_rate", precision: 5, scale: 2
    t.uuid "based_on_vehicle_ids", array: true
    t.index ["share_token"], name: "index_hangar_plans_on_share_token", unique: true
    t.index ["user_id", "name"], name: "index_hangar_plans_on_user_id_and_name", unique: true
  end

  create_table "hangar_pledge_item_model_paints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_pledge_item_id", null: false
    t.uuid "model_paint_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["hangar_pledge_item_id", "model_paint_id"], name: "index_hangar_pledge_item_model_paints_on_item_and_paint", unique: true
    t.index ["model_paint_id"], name: "index_hangar_pledge_item_model_paints_on_model_paint_id"
  end

  create_table "hangar_pledge_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "rsi_pledge_id", null: false
    t.string "kind", null: false
    t.string "name", null: false
    t.integer "quantity", default: 1, null: false
    t.string "image_url"
    t.string "pledge_name"
    t.decimal "pledge_value", precision: 15, scale: 2
    t.integer "pledge_item_count"
    t.date "pledge_created_on"
    t.boolean "meltable", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "rsi_page"
    t.uuid "component_id"
    t.uuid "equipment_id"
    t.boolean "rsi_page_upgrades_only", default: false, null: false
    t.boolean "ship_module", default: false, null: false
    t.index ["component_id"], name: "index_hangar_pledge_items_on_component_id"
    t.index ["equipment_id"], name: "index_hangar_pledge_items_on_equipment_id"
    t.index ["user_id", "kind", "rsi_pledge_id", "name"], name: "index_hangar_pledge_items_on_user_kind_pledge_name", unique: true
  end

  create_table "hardpoint_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hardpoint_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.uuid "component_id"
    t.integer "min_size"
    t.integer "max_size"
    t.string "types"
    t.string "port_tags"
    t.string "required_tags"
    t.string "flags"
    t.integer "group"
    t.integer "category"
    t.string "group_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "sub_types"
    t.index ["component_id"], name: "index_hardpoint_builds_on_component_id"
    t.index ["environment", "version"], name: "index_hardpoint_builds_on_environment_and_version"
    t.index ["hardpoint_id", "environment", "version"], name: "index_hardpoint_builds_on_hardpoint_and_build", unique: true
  end

  create_table "hardpoints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_name"
    t.integer "min_size"
    t.integer "max_size"
    t.string "types"
    t.string "parent_type", null: false
    t.uuid "parent_id", null: false
    t.uuid "component_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "source"
    t.integer "group"
    t.integer "category"
    t.string "group_key"
    t.string "matrix_key"
    t.string "details"
    t.string "port_tags"
    t.string "required_tags"
    t.string "flags"
    t.string "sub_types"
    t.index ["component_id"], name: "index_hardpoints_on_component_id"
    t.index ["parent_type", "parent_id", "sc_name"], name: "index_hardpoints_on_parent_and_sc_name", unique: true, where: "(source = 1)"
    t.index ["parent_type", "parent_id"], name: "index_hardpoints_on_parent"
  end

  create_table "homepage_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "featured_model_ids", default: [], null: false, array: true
    t.boolean "featured_random", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "featured_hidden", default: false, null: false
  end

  create_table "images", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "gallery_id"
    t.string "gallery_type", limit: 255
    t.boolean "enabled", default: false, null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.boolean "background", default: true
    t.boolean "global", default: true
    t.string "caption"
    t.string "gallery_name"
    t.string "gallery_slug"
    t.index ["gallery_id"], name: "index_images_on_gallery_id"
  end

  create_table "imports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "type"
    t.string "version"
    t.datetime "started_at", precision: nil
    t.datetime "finished_at", precision: nil
    t.datetime "failed_at", precision: nil
    t.string "aasm_state"
    t.text "info"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "input"
    t.jsonb "output"
    t.uuid "user_id"
    t.text "import_data"
    t.uuid "admin_user_id"
    t.datetime "cancelled_at"
    t.datetime "cancel_requested_at"
    t.uuid "hangar_group_id"
    t.boolean "add_bundled_vehicles", default: true, null: false
    t.string "unmatched_vehicles_action", default: "wishlist", null: false
    t.uuid "unmatched_hangar_group_id"
    t.boolean "sync_paints", default: true, null: false
    t.boolean "sync_hangar_flair", default: true, null: false
    t.boolean "sync_equipment", default: true, null: false
    t.boolean "sync_ccus", default: false, null: false
    t.boolean "sync_ship_components", default: true, null: false
    t.string "sync_scope", default: "full", null: false
    t.jsonb "progress"
    t.datetime "progressed_at"
    t.index ["aasm_state", "type"], name: "index_imports_on_aasm_state_and_type"
    t.index ["admin_user_id"], name: "index_imports_on_admin_user_id"
    t.index ["hangar_group_id"], name: "index_imports_on_hangar_group_id"
    t.index ["type", "id"], name: "index_imports_on_type_and_id"
    t.index ["unmatched_hangar_group_id"], name: "index_imports_on_unmatched_hangar_group_id"
    t.index ["user_id"], name: "index_imports_on_user_id"
  end

  create_table "inventories", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "holder_type", null: false
    t.uuid "holder_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.string "location"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "vehicle_id"
    t.string "image_preset"
    t.uuid "location_id"
    t.boolean "personal", default: false, null: false
    t.integer "capacity_scu"
    t.decimal "dimension_x", precision: 8, scale: 2
    t.decimal "dimension_y", precision: 8, scale: 2
    t.decimal "dimension_z", precision: 8, scale: 2
    t.index "holder_type, holder_id, lower((name)::text)", name: "index_inventories_on_holder_and_lower_name", unique: true, where: "(vehicle_id IS NULL)"
    t.index ["holder_type", "holder_id", "slug"], name: "index_inventories_on_holder_type_and_holder_id_and_slug", unique: true, where: "(vehicle_id IS NULL)"
    t.index ["holder_type", "holder_id"], name: "index_inventories_on_holder_personal", unique: true, where: "personal"
    t.index ["holder_type", "holder_id"], name: "index_inventories_on_holder_type_and_holder_id"
    t.index ["location_id"], name: "index_inventories_on_location_id"
    t.index ["vehicle_id"], name: "index_inventories_on_vehicle_id", unique: true, where: "(vehicle_id IS NOT NULL)"
  end

  create_table "inventory_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "inventory_id", null: false
    t.string "item_type"
    t.uuid "item_id"
    t.string "name", null: false
    t.integer "category", default: 0, null: false
    t.integer "entry_type", default: 0, null: false
    t.decimal "quantity", precision: 16, scale: 3, default: "0.0", null: false
    t.integer "unit", default: 0, null: false
    t.integer "quality", default: 0
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "inventory_position_id", null: false
    t.uuid "inventory_transfer_id"
    t.string "source_pledge_item_key"
    t.uuid "crafted_blueprint_id"
    t.jsonb "crafted_qualities"
    t.uuid "fleet_contract_id"
    t.uuid "fleet_contract_contributor_id"
    t.index ["crafted_blueprint_id"], name: "index_inventory_items_on_crafted_blueprint_id"
    t.index ["fleet_contract_contributor_id"], name: "index_inventory_items_on_fleet_contract_contributor_id", where: "(fleet_contract_contributor_id IS NOT NULL)"
    t.index ["fleet_contract_id"], name: "index_inventory_items_on_fleet_contract_id", where: "(fleet_contract_id IS NOT NULL)"
    t.index ["inventory_id"], name: "index_inventory_items_on_inventory_id"
    t.index ["inventory_position_id"], name: "index_inventory_items_on_inventory_position_id"
    t.index ["inventory_transfer_id"], name: "index_inventory_items_on_inventory_transfer_id"
    t.index ["source_pledge_item_key"], name: "index_inventory_items_on_source_pledge_item_key"
  end

  create_table "inventory_positions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "inventory_id", null: false
    t.string "name", null: false
    t.integer "category", default: 0, null: false
    t.integer "unit", default: 0, null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "placements", default: [], null: false
    t.index ["inventory_id", "name", "category", "unit"], name: "index_inventory_positions_on_inventory_and_identity", unique: true
    t.index ["inventory_id", "slug"], name: "index_inventory_positions_on_inventory_and_slug", unique: true
  end

  create_table "inventory_transfer_reports", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "inventory_transfer_id", null: false
    t.uuid "reporter_id"
    t.uuid "fleet_id"
    t.integer "reason", default: 0, null: false
    t.text "note"
    t.string "aasm_state", default: "open", null: false
    t.uuid "reviewed_by_id"
    t.datetime "reviewed_at"
    t.text "resolution_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_transfer_reports_on_open_created_at", where: "((aasm_state)::text = 'open'::text)"
    t.index ["fleet_id"], name: "index_inventory_transfer_reports_on_fleet_id"
    t.index ["inventory_transfer_id", "reporter_id"], name: "index_transfer_reports_on_transfer_and_reporter", unique: true, where: "(reporter_id IS NOT NULL)"
    t.index ["inventory_transfer_id"], name: "index_inventory_transfer_reports_on_inventory_transfer_id"
    t.index ["reporter_id"], name: "index_inventory_transfer_reports_on_reporter_id"
    t.index ["reviewed_by_id"], name: "index_inventory_transfer_reports_on_reviewed_by_id"
  end

  create_table "inventory_transfer_rules", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "fleet_id"
    t.uuid "subject_user_id"
    t.uuid "subject_fleet_id"
    t.integer "effect", default: 0, null: false
    t.text "note"
    t.uuid "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_inventory_transfer_rules_on_created_by_id"
    t.index ["fleet_id", "subject_fleet_id"], name: "index_transfer_rules_on_fleet_and_subject_fleet", unique: true, where: "((fleet_id IS NOT NULL) AND (subject_fleet_id IS NOT NULL))"
    t.index ["fleet_id", "subject_user_id"], name: "index_transfer_rules_on_fleet_and_subject_user", unique: true, where: "((fleet_id IS NOT NULL) AND (subject_user_id IS NOT NULL))"
    t.index ["fleet_id"], name: "index_inventory_transfer_rules_on_fleet_id"
    t.index ["subject_fleet_id"], name: "index_inventory_transfer_rules_on_subject_fleet_id"
    t.index ["subject_user_id"], name: "index_inventory_transfer_rules_on_subject_user_id"
    t.index ["user_id", "subject_fleet_id"], name: "index_transfer_rules_on_user_and_subject_fleet", unique: true, where: "((user_id IS NOT NULL) AND (subject_fleet_id IS NOT NULL))"
    t.index ["user_id", "subject_user_id"], name: "index_transfer_rules_on_user_and_subject_user", unique: true, where: "((user_id IS NOT NULL) AND (subject_user_id IS NOT NULL))"
    t.index ["user_id"], name: "index_inventory_transfer_rules_on_user_id"
    t.check_constraint "((subject_user_id IS NOT NULL)::integer + (subject_fleet_id IS NOT NULL)::integer) = 1", name: "inventory_transfer_rules_exactly_one_subject"
    t.check_constraint "((user_id IS NOT NULL)::integer + (fleet_id IS NOT NULL)::integer) = 1", name: "inventory_transfer_rules_exactly_one_holder"
  end

  create_table "inventory_transfers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "source_inventory_id"
    t.uuid "source_fleet_inventory_id"
    t.uuid "destination_inventory_id"
    t.uuid "destination_fleet_inventory_id"
    t.uuid "recipient_id"
    t.uuid "recipient_fleet_id"
    t.uuid "initiated_by_id"
    t.uuid "resolved_by_id"
    t.string "aasm_state", default: "pending", null: false
    t.text "note"
    t.datetime "expires_at"
    t.datetime "completed_at"
    t.datetime "declined_at"
    t.datetime "cancelled_at"
    t.datetime "expired_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_contract_id"
    t.uuid "fleet_contract_contributor_id"
    t.index ["destination_fleet_inventory_id"], name: "index_inventory_transfers_on_destination_fleet_inventory_id"
    t.index ["destination_inventory_id"], name: "index_inventory_transfers_on_destination_inventory_id"
    t.index ["expires_at"], name: "index_inventory_transfers_on_pending_expires_at", where: "((aasm_state)::text = 'pending'::text)"
    t.index ["fleet_contract_contributor_id"], name: "index_inventory_transfers_on_contract_contributor", where: "(fleet_contract_contributor_id IS NOT NULL)"
    t.index ["fleet_contract_id"], name: "index_inventory_transfers_on_fleet_contract_id", where: "(fleet_contract_id IS NOT NULL)"
    t.index ["initiated_by_id"], name: "index_inventory_transfers_on_initiated_by_id"
    t.index ["recipient_fleet_id"], name: "index_inventory_transfers_on_pending_recipient_fleet", where: "((aasm_state)::text = 'pending'::text)"
    t.index ["recipient_fleet_id"], name: "index_inventory_transfers_on_recipient_fleet_id"
    t.index ["recipient_id"], name: "index_inventory_transfers_on_pending_recipient", where: "((aasm_state)::text = 'pending'::text)"
    t.index ["recipient_id"], name: "index_inventory_transfers_on_recipient_id"
    t.index ["resolved_by_id"], name: "index_inventory_transfers_on_resolved_by_id"
    t.index ["source_fleet_inventory_id"], name: "index_inventory_transfers_on_source_fleet_inventory_id"
    t.index ["source_inventory_id"], name: "index_inventory_transfers_on_source_inventory_id"
    t.check_constraint "((destination_inventory_id IS NOT NULL)::integer + (destination_fleet_inventory_id IS NOT NULL)::integer) <= 1", name: "inventory_transfers_at_most_one_destination"
    t.check_constraint "((recipient_id IS NOT NULL)::integer + (recipient_fleet_id IS NOT NULL)::integer) <= 1", name: "inventory_transfers_at_most_one_recipient"
    t.check_constraint "destination_fleet_inventory_id IS NULL OR destination_fleet_inventory_id <> source_fleet_inventory_id", name: "inventory_transfers_not_to_itself_fleet"
    t.check_constraint "destination_inventory_id IS NULL OR destination_inventory_id <> source_inventory_id", name: "inventory_transfers_not_to_itself"
  end

  create_table "item_price_snapshots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.string "location", null: false
    t.integer "price_type", null: false
    t.integer "time_range"
    t.decimal "price", precision: 15, scale: 2, null: false
    t.date "recorded_on", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "terminal_id"
    t.index ["item_type", "item_id", "location", "terminal_id", "price_type", "time_range", "recorded_on"], name: "index_item_price_snapshots_on_item_and_day", unique: true, nulls_not_distinct: true
    t.index ["item_type", "item_id", "recorded_on"], name: "index_item_price_snapshots_on_item_and_recorded_on"
    t.index ["recorded_on"], name: "index_item_price_snapshots_on_recorded_on"
  end

  create_table "item_prices", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "price_type"
    t.decimal "price", precision: 15, scale: 2
    t.string "location"
    t.string "location_url"
    t.integer "time_range"
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "terminal_id"
    t.integer "scu"
    t.datetime "source_updated_at"
    t.uuid "shop_id"
    t.index ["item_type", "item_id"], name: "index_item_prices_on_item"
    t.index ["shop_id"], name: "index_item_prices_on_shop_id"
    t.index ["terminal_id"], name: "index_item_prices_on_terminal_id"
  end

  create_table "landing_services", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_landing_services_on_key", unique: true
  end

  create_table "loading_screens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name", null: false
    t.string "etag"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["version", "name"], name: "index_loading_screens_on_version_and_name", unique: true
  end

  create_table "loadout_stats", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "fitting_type", null: false
    t.uuid "fitting_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.integer "max_weapon_size"
    t.jsonb "weapon_sizes", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.float "alpha"
    t.float "burst_dps"
    t.float "sustained_dps_min"
    t.float "sustained_dps_max"
    t.integer "formula_version"
    t.index ["fitting_type", "fitting_id", "environment"], name: "index_loadout_stats_on_fitting_and_environment", unique: true
  end

  create_table "location_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "location_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.text "description"
    t.string "kind"
    t.string "game_type"
    t.boolean "shown_on_starmap", default: false, null: false
    t.boolean "shown_with_parent_only", default: false, null: false
    t.boolean "always_shown", default: false, null: false
    t.boolean "quantum_travel_destination", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "resources", default: [], null: false
    t.string "body_type"
    t.jsonb "facilities"
    t.float "position", array: true
    t.float "radius"
    t.string "jurisdiction"
    t.boolean "lawful"
    t.string "amenities", default: [], null: false, array: true
    t.string "armistice"
    t.boolean "trespass_areas"
    t.jsonb "armistice_sphere"
    t.index ["environment", "name"], name: "index_location_builds_on_environment_and_name"
    t.index ["environment", "version"], name: "index_location_builds_on_environment_and_version"
    t.index ["location_id", "environment", "version"], name: "index_location_builds_on_location_and_build", unique: true
    t.index ["location_id"], name: "index_location_builds_on_location_id"
  end

  create_table "location_surfaces", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "location_id", null: false
    t.string "environment", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id", "environment"], name: "index_location_surfaces_on_location_id_and_environment", unique: true
  end

  create_table "locations", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_key", null: false
    t.text "sc_refs", default: [], null: false, array: true
    t.string "slug", null: false
    t.string "name"
    t.text "description"
    t.string "kind"
    t.string "game_type"
    t.uuid "parent_id"
    t.uuid "map_parent_id"
    t.uuid "system_id"
    t.boolean "shown_on_starmap", default: false, null: false
    t.boolean "shown_with_parent_only", default: false, null: false
    t.boolean "always_shown", default: false, null: false
    t.boolean "quantum_travel_destination", default: false, null: false
    t.text "mission_template_refs", default: [], null: false, array: true
    t.string "version"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "resources", default: [], null: false
    t.string "color"
    t.string "body_type"
    t.jsonb "appearance_seed", default: {}, null: false
    t.jsonb "facilities"
    t.float "position", array: true
    t.float "radius"
    t.string "jurisdiction"
    t.boolean "lawful"
    t.string "amenities", default: [], null: false, array: true
    t.string "armistice"
    t.boolean "trespass_areas"
    t.jsonb "armistice_sphere"
    t.index ["map_parent_id"], name: "index_locations_on_map_parent_id"
    t.index ["mission_template_refs"], name: "index_locations_on_mission_template_refs", using: :gin
    t.index ["name"], name: "index_locations_on_name"
    t.index ["parent_id"], name: "index_locations_on_parent_id"
    t.index ["sc_key"], name: "index_locations_on_sc_key", unique: true
    t.index ["sc_refs"], name: "index_locations_on_sc_refs", using: :gin
    t.index ["slug"], name: "index_locations_on_slug", unique: true
    t.index ["system_id"], name: "index_locations_on_system_id"
    t.index ["version"], name: "index_locations_on_version"
  end

  create_table "maintenance_tasks_runs", force: :cascade do |t|
    t.string "task_name", null: false
    t.datetime "started_at", precision: nil
    t.datetime "ended_at", precision: nil
    t.float "time_running", default: 0.0, null: false
    t.bigint "tick_count", default: 0, null: false
    t.bigint "tick_total"
    t.string "job_id"
    t.string "cursor"
    t.string "status", default: "enqueued", null: false
    t.string "error_class"
    t.string "error_message"
    t.text "backtrace"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "arguments"
    t.integer "lock_version", default: 0, null: false
    t.text "metadata"
    t.index ["task_name", "status", "created_at"], name: "index_maintenance_tasks_runs", order: { created_at: :desc }
  end

  create_table "manufacturers", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", limit: 255
    t.string "slug", limit: 255
    t.string "known_for", limit: 255
    t.text "description"
    t.integer "rsi_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "code"
    t.string "long_name"
    t.string "code_mapping"
    t.string "sc_ref"
    t.string "icon_path"
    t.boolean "icon_overridden", default: false, null: false
    t.boolean "logo_overridden", default: false, null: false
    t.string "short_name"
    t.string "shipyard"
    t.uuid "shipyard_location_id"
    t.index ["shipyard_location_id"], name: "index_manufacturers_on_shipyard_location_id"
    t.index ["slug"], name: "index_manufacturers_on_slug", unique: true
  end

  create_table "markdown_images", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "created_at"], name: "index_markdown_images_on_user_id_and_created_at"
  end

  create_table "marker_fleets", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "marker_id", null: false
    t.uuid "fleet_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fleet_id"], name: "index_marker_fleets_on_fleet_id"
    t.index ["marker_id", "fleet_id"], name: "index_marker_fleets_on_marker_id_and_fleet_id", unique: true
  end

  create_table "markers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "location_id"
    t.string "name", null: false
    t.string "note", default: "", null: false
    t.string "kind", null: false
    t.string "near"
    t.string "ship"
    t.boolean "received", default: false, null: false
    t.jsonb "position", null: false
    t.string "squad_code"
    t.boolean "friends", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id"], name: "index_markers_on_location_id"
    t.index ["squad_code"], name: "index_markers_on_squad_code", where: "(squad_code IS NOT NULL)"
    t.index ["user_id"], name: "index_markers_on_user_id"
  end

  create_table "message_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.binary "payload"
    t.uuid "message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "messages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "from"
    t.uuid "user_id"
    t.string "subject"
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "read", default: false
    t.boolean "archived", default: false
    t.string "email"
    t.text "to"
    t.text "from_raw"
  end

  create_table "mission_ship_models", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "mission_ship_id", null: false
    t.uuid "model_id", null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["mission_ship_id", "model_id"], name: "index_mission_ship_models_on_ship_and_model", unique: true
    t.index ["mission_ship_id", "position"], name: "index_mission_ship_models_on_ship_and_position"
    t.index ["model_id"], name: "index_mission_ship_models_on_model_id"
  end

  create_table "mission_ships", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id"
    t.string "title"
    t.text "description"
    t.string "classification"
    t.string "min_size"
    t.string "max_size"
    t.integer "min_crew"
    t.decimal "min_cargo"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "mission_team_id", null: false
    t.string "foci", default: [], null: false, array: true
    t.uuid "vehicle_id"
    t.index ["mission_team_id", "position"], name: "index_mission_ships_on_mission_team_id_and_position"
    t.index ["model_id"], name: "index_mission_ships_on_model_id"
    t.index ["vehicle_id"], name: "index_mission_ships_on_vehicle_id"
  end

  create_table "mission_slot_candidates", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "mission_slot_id", null: false
    t.uuid "fleet_squadron_membership_id"
    t.uuid "vehicle_id"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_membership_id"
    t.index ["fleet_membership_id"], name: "index_mission_slot_candidates_on_fleet_membership_id"
    t.index ["fleet_squadron_membership_id"], name: "index_mission_slot_candidates_on_fleet_squadron_membership_id"
    t.index ["mission_slot_id", "fleet_membership_id"], name: "index_mission_slot_candidates_on_slot_and_fleet_membership", unique: true
    t.index ["mission_slot_id", "fleet_squadron_membership_id"], name: "index_mission_slot_candidates_on_slot_and_membership", unique: true
    t.index ["vehicle_id"], name: "index_mission_slot_candidates_on_vehicle_id"
    t.check_constraint "num_nonnulls(fleet_squadron_membership_id, fleet_membership_id) = 1", name: "mission_slot_candidates_one_member"
  end

  create_table "mission_slots", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "slottable_type", null: false
    t.uuid "slottable_id", null: false
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "model_position_id"
    t.boolean "lead", default: false, null: false
    t.string "role"
    t.index ["model_position_id"], name: "index_mission_slots_on_model_position_id"
    t.index ["slottable_type", "slottable_id", "position"], name: "index_mission_slots_on_slottable_and_position"
    t.index ["slottable_type", "slottable_id"], name: "index_mission_slots_one_lead_per_slottable", unique: true, where: "lead"
  end

  create_table "mission_teams", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "mission_id"
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_squadron_id"
    t.uuid "fleet_squadron_flight_id"
    t.uuid "source_flight_id"
    t.uuid "fleet_task_force_id"
    t.uuid "source_task_force_id"
    t.index ["fleet_squadron_flight_id"], name: "index_mission_teams_on_fleet_squadron_flight_id", unique: true
    t.index ["fleet_squadron_id"], name: "index_mission_teams_on_fleet_squadron_id"
    t.index ["fleet_task_force_id"], name: "index_mission_teams_on_fleet_task_force_id", unique: true
    t.index ["mission_id", "position"], name: "index_mission_teams_on_mission_id_and_position"
    t.index ["source_flight_id"], name: "index_mission_teams_on_source_flight_id"
    t.index ["source_task_force_id"], name: "index_mission_teams_on_source_task_force_id"
    t.check_constraint "num_nonnulls(mission_id, fleet_squadron_flight_id, fleet_task_force_id) = 1", name: "mission_teams_one_owner"
  end

  create_table "missions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "fleet_id", null: false
    t.uuid "created_by_id", null: false
    t.string "title", null: false
    t.string "slug", null: false
    t.text "description"
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "category", default: 0, null: false
    t.string "scenario"
    t.string "cover_image_preset"
    t.string "status", default: "draft", null: false
    t.index ["fleet_id", "archived_at"], name: "index_missions_on_fleet_id_and_archived_at"
    t.index ["fleet_id", "category"], name: "index_missions_on_fleet_id_and_category"
    t.index ["fleet_id", "scenario"], name: "index_missions_on_fleet_id_and_scenario"
    t.index ["fleet_id", "slug"], name: "index_missions_on_fleet_id_and_slug", unique: true
    t.index ["fleet_id", "status"], name: "index_missions_on_fleet_id_and_status"
  end

  create_table "model_build_changes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id", null: false
    t.string "environment", null: false
    t.string "from_version", null: false
    t.string "to_version", null: false
    t.string "field", null: false
    t.decimal "old_value", precision: 15, scale: 2
    t.decimal "new_value", precision: 15, scale: 2
    t.datetime "recorded_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["environment", "to_version"], name: "index_model_build_changes_on_build"
    t.index ["model_id", "environment", "to_version", "field"], name: "index_model_build_changes_on_model_and_field", unique: true
    t.index ["recorded_at"], name: "index_model_build_changes_on_recorded_at"
  end

  create_table "model_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "ejection_seats"
    t.uuid "model_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.decimal "mass", precision: 15, scale: 2
    t.decimal "hull_health", precision: 15, scale: 2
    t.jsonb "hull_parts"
    t.jsonb "hull_doors"
    t.integer "weapon_pool_size"
    t.jsonb "signature_cross_section"
    t.boolean "ground", default: false
    t.decimal "personal_inventory", precision: 15, scale: 2
    t.string "cargo_holds"
    t.string "quantum_fuel_tanks"
    t.string "hydrogen_fuel_tanks"
    t.string "external_fuel_tanks"
    t.string "refuel_boom"
    t.decimal "scm_speed", precision: 15, scale: 2
    t.decimal "scm_speed_boosted", precision: 15, scale: 2
    t.decimal "reverse_speed_boosted", precision: 15, scale: 2
    t.decimal "max_speed", precision: 15, scale: 2
    t.decimal "pitch", precision: 15, scale: 2
    t.decimal "pitch_boosted", precision: 15, scale: 2
    t.decimal "yaw", precision: 15, scale: 2
    t.decimal "yaw_boosted", precision: 15, scale: 2
    t.decimal "roll", precision: 15, scale: 2
    t.decimal "roll_boosted", precision: 15, scale: 2
    t.decimal "ground_max_speed", precision: 15, scale: 2
    t.decimal "ground_reverse_speed", precision: 15, scale: 2
    t.decimal "ground_acceleration", precision: 15, scale: 2
    t.decimal "ground_deceleration", precision: 15, scale: 2
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "fuel_consumption", precision: 15, scale: 2
    t.decimal "main_acceleration", precision: 15, scale: 2
    t.decimal "retro_acceleration", precision: 15, scale: 2
    t.integer "crew"
    t.string "storage_containers"
    t.integer "beds"
    t.string "weapon_racks"
    t.integer "lockers"
    t.jsonb "weapon_regen_modifier"
    t.jsonb "landing_services"
    t.jsonb "servicing_areas"
    t.decimal "cargo", precision: 15, scale: 2
    t.jsonb "insurance"
    t.jsonb "penetration_multipliers"
    t.string "medical_beds"
    t.jsonb "fabricator"
    t.index ["environment", "version"], name: "index_model_builds_on_environment_and_version"
    t.index ["model_id", "environment", "version"], name: "index_model_builds_on_model_and_build", unique: true
  end

  create_table "model_hardpoint_transforms", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id", null: false
    t.jsonb "data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "doors"
    t.jsonb "extended_data"
    t.jsonb "extended_doors"
    t.jsonb "landed_data"
    t.jsonb "landed_doors"
    t.index ["model_id"], name: "index_model_hardpoint_transforms_on_model_id", unique: true
  end

  create_table "model_loaners", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id"
    t.uuid "loaner_model_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "hidden", default: false
    t.uuid "model_module_id"
    t.index ["model_module_id"], name: "index_model_loaners_on_model_module_id"
  end

  create_table "model_module_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_module_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.text "description"
    t.string "cargo_holds"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "medical_beds"
    t.index ["environment", "version"], name: "index_model_module_builds_on_environment_and_version"
    t.index ["model_module_id", "environment", "version"], name: "index_model_module_builds_on_module_and_build", unique: true
  end

  create_table "model_module_package_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_module_package_id"
    t.uuid "model_module_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "model_module_packages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id"
    t.string "name"
    t.string "slug"
    t.text "description"
    t.boolean "hidden", default: true
    t.boolean "active", default: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "pledge_price", precision: 15, scale: 2
  end

  create_table "model_modules", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.string "slug"
    t.text "description"
    t.uuid "manufacturer_id"
    t.boolean "active", default: true
    t.boolean "hidden", default: true
    t.string "production_status"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.decimal "pledge_price", precision: 15, scale: 2
    t.string "sc_key"
    t.decimal "cargo", precision: 15, scale: 2
    t.string "cargo_holds"
    t.decimal "price", precision: 15, scale: 2
    t.string "medical_beds"
  end

  create_table "model_paints", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.uuid "model_id"
    t.string "slug"
    t.string "description"
    t.decimal "pledge_price", precision: 15, scale: 2
    t.boolean "active", default: true
    t.boolean "hidden", default: true
    t.datetime "store_images_updated_at", precision: nil
    t.string "store_url"
    t.integer "rsi_id"
    t.string "rsi_name"
    t.string "rsi_slug"
    t.string "rsi_description"
    t.string "rsi_store_url"
    t.datetime "last_updated_at", precision: nil
    t.boolean "on_sale", default: false
    t.string "production_status"
    t.string "production_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "component_id"
    t.string "views_digest"
    t.jsonb "view_md5s", default: {}, null: false
    t.index ["component_id"], name: "index_model_paints_on_component_id"
  end

  create_table "model_positions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id", null: false
    t.string "name", null: false
    t.integer "position_type", null: false
    t.uuid "hardpoint_id"
    t.integer "source", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["model_id", "hardpoint_id"], name: "index_model_positions_on_model_id_and_hardpoint_id", unique: true, where: "(hardpoint_id IS NOT NULL)"
    t.index ["model_id"], name: "index_model_positions_on_model_id"
  end

  create_table "model_sales", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["model_id", "started_at"], name: "index_model_sales_on_model_id_and_started_at", unique: true
    t.index ["model_id"], name: "index_model_sales_on_model_id_ongoing", unique: true, where: "(ended_at IS NULL)"
    t.index ["started_at"], name: "index_model_sales_on_started_at"
  end

  create_table "model_snub_crafts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id", null: false
    t.uuid "snub_craft_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "model_module_id"
    t.index ["model_module_id"], name: "index_model_snub_crafts_on_model_module_id"
  end

  create_table "model_upgrades", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.string "slug"
    t.text "description"
    t.boolean "active", default: false
    t.boolean "hidden", default: true
    t.decimal "pledge_price", precision: 15, scale: 2
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "models", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.integer "ejection_seats"
    t.string "name", limit: 255
    t.string "slug", limit: 255
    t.text "description"
    t.string "store_url", limit: 255
    t.string "classification", limit: 255
    t.integer "rsi_id"
    t.uuid "manufacturer_id"
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.string "production_status", limit: 255
    t.string "production_note", limit: 255
    t.boolean "on_sale", default: false
    t.decimal "pledge_price", precision: 15, scale: 2
    t.decimal "length", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "beam", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "height", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "mass", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "cargo", precision: 15, scale: 2
    t.string "size"
    t.decimal "scm_speed", precision: 15, scale: 2
    t.decimal "pitch", precision: 15, scale: 2
    t.decimal "yaw", precision: 15, scale: 2
    t.decimal "roll", precision: 15, scale: 2
    t.datetime "store_images_updated_at", precision: nil
    t.boolean "hidden", default: true
    t.datetime "last_updated_at", precision: nil
    t.string "rsi_name"
    t.string "rsi_slug"
    t.boolean "notified", default: false
    t.boolean "active", default: true
    t.decimal "price", precision: 15, scale: 2
    t.uuid "base_model_id"
    t.integer "rsi_chassis_id"
    t.decimal "rsi_height", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "rsi_length", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "rsi_beam", precision: 15, scale: 2, default: "0.0", null: false
    t.decimal "rsi_cargo", precision: 15, scale: 2
    t.integer "dock_size"
    t.boolean "ground", default: false
    t.decimal "rsi_scm_speed", precision: 15, scale: 2
    t.decimal "rsi_max_speed", precision: 15, scale: 2
    t.decimal "rsi_pitch", precision: 15, scale: 2
    t.decimal "rsi_yaw", precision: 15, scale: 2
    t.decimal "rsi_roll", precision: 15, scale: 2
    t.text "rsi_description"
    t.string "rsi_size"
    t.string "rsi_focus"
    t.string "rsi_classification"
    t.string "rsi_store_url"
    t.decimal "rsi_mass", precision: 15, scale: 2, default: "0.0", null: false
    t.integer "model_paints_count", default: 0
    t.integer "images_count", default: 0
    t.integer "videos_count", default: 0
    t.integer "upgrade_kits_count", default: 0
    t.integer "module_hardpoints_count", default: 0
    t.decimal "max_speed", precision: 15, scale: 2
    t.decimal "hydrogen_fuel_tank_size", precision: 15, scale: 2
    t.decimal "quantum_fuel_tank_size", precision: 15, scale: 2
    t.string "cargo_holds"
    t.string "hydrogen_fuel_tanks"
    t.string "quantum_fuel_tanks"
    t.boolean "holo_colored", default: false
    t.string "sales_page_url"
    t.string "erkul_identifier"
    t.decimal "fleetchart_offset_length", precision: 15, scale: 2
    t.decimal "ground_max_speed", precision: 15, scale: 2
    t.decimal "ground_reverse_speed", precision: 15, scale: 2
    t.decimal "ground_acceleration", precision: 15, scale: 2
    t.decimal "ground_deceleration", precision: 15, scale: 2
    t.integer "loaners_count", default: 0, null: false
    t.decimal "sc_length", precision: 15, scale: 2
    t.decimal "sc_beam", precision: 15, scale: 2
    t.decimal "sc_height", precision: 15, scale: 2
    t.string "rsi_ctm_url"
    t.string "rsi_pledge_slug"
    t.integer "rsi_pledge_value"
    t.boolean "adi_map", default: false
    t.decimal "scm_speed_boosted", precision: 15, scale: 2
    t.decimal "pitch_boosted", precision: 15, scale: 2
    t.decimal "yaw_boosted", precision: 15, scale: 2
    t.decimal "reverse_speed_boosted", precision: 15, scale: 2
    t.decimal "roll_boosted", precision: 15, scale: 2
    t.decimal "fuel_consumption", precision: 15, scale: 2
    t.decimal "fleetchart_offset_beam", precision: 15, scale: 2
    t.string "legacy_slug"
    t.boolean "in_game", default: false, null: false
    t.string "sc_key"
    t.boolean "positions_need_curation", default: false
    t.boolean "player_ownable", default: true, null: false
    t.decimal "extended_length", precision: 15, scale: 2
    t.decimal "extended_beam", precision: 15, scale: 2
    t.decimal "extended_height", precision: 15, scale: 2
    t.decimal "extended_fleetchart_offset_length", precision: 15, scale: 2
    t.decimal "extended_fleetchart_offset_beam", precision: 15, scale: 2
    t.string "external_fuel_tanks"
    t.string "refuel_boom"
    t.decimal "hull_health", precision: 15, scale: 2
    t.jsonb "hull_parts"
    t.integer "weapon_pool_size"
    t.jsonb "hull_doors"
    t.jsonb "signature_cross_section"
    t.decimal "personal_inventory", precision: 15, scale: 2
    t.decimal "main_acceleration", precision: 15, scale: 2
    t.decimal "retro_acceleration", precision: 15, scale: 2
    t.string "vehicle_size"
    t.decimal "landed_length", precision: 15, scale: 2
    t.decimal "landed_beam", precision: 15, scale: 2
    t.decimal "landed_height", precision: 15, scale: 2
    t.decimal "landed_fleetchart_offset_length", precision: 15, scale: 2
    t.decimal "landed_fleetchart_offset_beam", precision: 15, scale: 2
    t.datetime "dimensions_measured_at"
    t.boolean "ingame_only", default: false, null: false
    t.boolean "can_land_on_planets", default: true, null: false
    t.integer "crew"
    t.integer "rsi_crew"
    t.jsonb "pending_trims", default: {}, null: false
    t.boolean "keep_cargo", default: false, null: false
    t.string "storage_containers"
    t.integer "beds"
    t.string "weapon_racks"
    t.integer "lockers"
    t.string "ship_views_digest"
    t.jsonb "ship_view_md5s", default: {}, null: false
    t.jsonb "weapon_regen_modifier"
    t.string "first_seen_version"
    t.string "foci", default: [], null: false, array: true
    t.boolean "stealth", default: false, null: false
    t.string "sc_role"
    t.datetime "ccu_source_seen_at"
    t.datetime "ccu_target_seen_at"
    t.boolean "ccu_on_sale", default: false, null: false
    t.string "ccu_override"
    t.uuid "ccu_target_source_ids", array: true
    t.uuid "command_module_id"
    t.jsonb "landing_services"
    t.jsonb "servicing_areas"
    t.jsonb "servicing_area_names", default: {}, null: false
    t.integer "rsi_standalone_sku_id"
    t.integer "rsi_upgrade_sku_id"
    t.jsonb "insurance"
    t.jsonb "penetration_multipliers"
    t.string "medical_beds"
    t.jsonb "fabricator"
    t.index ["base_model_id"], name: "index_models_on_base_model_id"
    t.index ["classification"], name: "index_models_on_classification"
    t.index ["command_module_id"], name: "index_models_on_command_module_id"
    t.index ["foci"], name: "index_models_on_foci", using: :gin
    t.index ["legacy_slug"], name: "index_models_on_legacy_slug"
    t.index ["manufacturer_id", "name"], name: "index_models_on_manufacturer_id_and_name", unique: true
    t.index ["production_status"], name: "index_models_on_production_status"
    t.index ["size"], name: "index_models_on_size"
  end

  create_table "module_hardpoints", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id"
    t.uuid "model_module_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "slot"
    t.index ["model_id", "slot"], name: "index_module_hardpoints_on_model_id_and_slot"
  end

  create_table "notification_preferences", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "notification_type", null: false
    t.boolean "app", default: true, null: false
    t.boolean "mail", default: false, null: false
    t.boolean "push", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "discord", default: false, null: false
    t.index ["user_id", "notification_type"], name: "idx_on_user_id_notification_type_2ab4363e9b", unique: true
  end

  create_table "notifications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "notification_type", null: false
    t.string "title", null: false
    t.text "body"
    t.string "link"
    t.string "icon"
    t.datetime "read_at"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "record_type"
    t.uuid "record_id"
    t.datetime "archived_at"
    t.index ["expires_at"], name: "index_notifications_on_expires_at"
    t.index ["notification_type"], name: "index_notifications_on_notification_type"
    t.index ["record_type", "record_id"], name: "index_notifications_on_record"
    t.index ["user_id", "archived_at"], name: "index_notifications_on_user_id_and_archived_at"
    t.index ["user_id", "created_at"], name: "index_notifications_on_user_id_and_created_at", order: { created_at: :desc }
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id", "record_id", "notification_type"], name: "index_notifications_on_raffle_announcement_recipient", unique: true, where: "(((notification_type)::text = ANY (ARRAY[('raffle_started'::character varying)::text, ('raffle_last_day'::character varying)::text])) AND (record_id IS NOT NULL))"
    t.index ["user_id", "record_id"], name: "index_notifications_on_announcement_recipient", unique: true, where: "(((notification_type)::text = 'announcement'::text) AND (record_id IS NOT NULL))"
    t.index ["user_id", "record_id"], name: "index_notifications_on_fleet_announcement_recipient", unique: true, where: "(((notification_type)::text = 'fleet_announcement_posted'::text) AND (record_id IS NOT NULL))"
  end

  create_table "oauth_access_grants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "resource_owner_id", null: false
    t.uuid "application_id", null: false
    t.string "token", limit: 512, null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.string "code_challenge"
    t.string "code_challenge_method"
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "resource_owner_id"
    t.uuid "application_id", null: false
    t.text "token", null: false
    t.text "refresh_token"
    t.integer "expires_in"
    t.string "scopes"
    t.datetime "created_at", null: false
    t.datetime "revoked_at"
    t.string "previous_refresh_token", default: "", null: false
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret", limit: 512, null: false
    t.text "redirect_uri"
    t.string "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "owner_id"
    t.string "owner_type"
    t.string "aasm_state", default: "pending", null: false
    t.datetime "approved_at"
    t.datetime "rejected_at"
    t.text "rejection_reason"
    t.uuid "reviewed_by_id"
    t.index ["aasm_state"], name: "index_oauth_applications_on_aasm_state"
    t.index ["owner_id", "owner_type"], name: "index_oauth_applications_on_owner_id_and_owner_type"
    t.index ["reviewed_by_id"], name: "index_oauth_applications_on_reviewed_by_id"
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "oauth_openid_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "access_grant_id", null: false
    t.string "nonce", null: false
    t.index ["access_grant_id"], name: "index_oauth_openid_requests_on_access_grant_id"
  end

  create_table "omniauth_connections", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "uid", null: false
    t.integer "provider", null: false
    t.jsonb "auth_payload"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_omniauth_connections_on_provider_and_uid"
    t.index ["uid"], name: "index_omniauth_connections_on_patreon_uid", unique: true, where: "(provider = 6)"
    t.index ["user_id"], name: "index_omniauth_connections_on_user_id"
  end

  create_table "ore_builds", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "ore_id", null: false
    t.string "environment", null: false
    t.string "version", null: false
    t.string "name"
    t.decimal "instability", precision: 15, scale: 4
    t.decimal "resistance", precision: 15, scale: 4
    t.decimal "optimal_window_midpoint", precision: 15, scale: 4
    t.decimal "optimal_window_randomness", precision: 15, scale: 4
    t.decimal "optimal_window_thinness", precision: 15, scale: 4
    t.decimal "explosion_multiplier", precision: 15, scale: 4
    t.decimal "cluster_factor", precision: 15, scale: 4
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "density", precision: 7, scale: 3
    t.index ["environment", "version"], name: "index_ore_builds_on_environment_and_version"
    t.index ["ore_id", "environment", "version"], name: "index_ore_builds_on_ore_id_and_environment_and_version", unique: true
    t.index ["ore_id"], name: "index_ore_builds_on_ore_id"
  end

  create_table "ores", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "sc_ref", null: false
    t.string "sc_key", null: false
    t.string "slug", null: false
    t.string "name"
    t.string "version"
    t.uuid "commodity_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["commodity_id"], name: "index_ores_on_commodity_id"
    t.index ["sc_key"], name: "index_ores_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_ores_on_sc_ref", unique: true
    t.index ["slug"], name: "index_ores_on_slug", unique: true
  end

  create_table "outfit_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "outfit_id", null: false
    t.uuid "equipment_id", null: false
    t.integer "slot", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id"], name: "index_outfit_items_on_equipment_id"
    t.index ["outfit_id", "slot"], name: "index_outfit_items_on_outfit_id_and_slot", unique: true
  end

  create_table "outfit_stored_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "outfit_id", null: false
    t.uuid "equipment_id", null: false
    t.integer "holder", null: false
    t.integer "quantity", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["equipment_id"], name: "index_outfit_stored_items_on_equipment_id"
    t.index ["outfit_id", "holder", "equipment_id"], name: "idx_on_outfit_id_holder_equipment_id_e9187109db", unique: true
  end

  create_table "outfits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "held_weapon"
    t.string "body", default: "male", null: false
    t.uuid "character_face_id"
    t.index ["character_face_id"], name: "index_outfits_on_character_face_id"
    t.index ["user_id", "name"], name: "index_outfits_on_user_id_and_name", unique: true
  end

  create_table "payout_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "payout_ledger_id", null: false
    t.uuid "payout_participant_id", null: false
    t.integer "entry_type", default: 0, null: false
    t.decimal "amount", precision: 15, scale: 2, null: false
    t.string "description", null: false
    t.text "notes"
    t.datetime "occurred_at"
    t.uuid "recorded_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "review_status", default: 1, null: false
    t.datetime "reviewed_at"
    t.text "decline_reason"
    t.uuid "reviewed_by_id"
    t.index ["payout_ledger_id", "entry_type"], name: "index_payout_entries_on_payout_ledger_id_and_entry_type"
    t.index ["payout_ledger_id", "review_status"], name: "index_payout_entries_on_payout_ledger_id_and_review_status"
    t.index ["payout_participant_id"], name: "index_payout_entries_on_payout_participant_id"
  end

  create_table "payout_ledgers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "subject_type", null: false
    t.uuid "subject_id", null: false
    t.string "status", default: "open", null: false
    t.datetime "settled_at"
    t.uuid "settled_by_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["subject_type", "subject_id"], name: "index_payout_ledgers_on_subject_type_and_subject_id", unique: true
  end

  create_table "payout_participants", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "payout_ledger_id", null: false
    t.uuid "user_id"
    t.string "name"
    t.uuid "added_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "weight", precision: 9, scale: 6, default: "1.0", null: false
    t.uuid "fleet_id"
    t.boolean "payer", default: false, null: false
    t.index ["fleet_id"], name: "index_payout_participants_on_fleet_id"
    t.index ["payout_ledger_id", "fleet_id"], name: "index_payout_participants_unique_fleet_per_ledger", unique: true, where: "(fleet_id IS NOT NULL)"
    t.index ["payout_ledger_id", "user_id"], name: "index_payout_participants_unique_user_per_ledger", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["payout_ledger_id"], name: "index_payout_participants_on_payout_ledger_id"
    t.check_constraint "num_nonnulls(user_id, fleet_id) <= 1", name: "payout_participants_one_party"
  end

  create_table "payout_transfers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "payout_ledger_id", null: false
    t.uuid "from_participant_id", null: false
    t.uuid "to_participant_id", null: false
    t.decimal "amount", precision: 15, scale: 2, null: false
    t.datetime "confirmed_at"
    t.uuid "confirmed_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["from_participant_id"], name: "index_payout_transfers_on_from_participant_id"
    t.index ["payout_ledger_id"], name: "index_payout_transfers_on_payout_ledger_id"
    t.index ["to_participant_id"], name: "index_payout_transfers_on_to_participant_id"
  end

  create_table "push_subscriptions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "endpoint", null: false
    t.string "p256dh_key", null: false
    t.string "auth_key", null: false
    t.string "user_agent"
    t.datetime "last_delivered_at"
    t.datetime "last_failed_at"
    t.integer "failure_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "raffle_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "raffle_id", null: false
    t.uuid "user_id"
    t.string "username"
    t.text "email"
    t.datetime "conditions_accepted_at", null: false
    t.string "conditions_version", null: false
    t.integer "draw_position"
    t.datetime "won_at"
    t.datetime "claim_deadline_at"
    t.datetime "claimed_at"
    t.datetime "forfeited_at"
    t.string "claim_mail_message_id"
    t.string "claim_mail_status"
    t.string "prize_mail_message_id"
    t.string "prize_mail_status"
    t.datetime "prize_mail_sent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["claim_deadline_at"], name: "index_raffle_entries_on_claim_deadline_at", where: "((claimed_at IS NULL) AND (forfeited_at IS NULL))"
    t.index ["raffle_id", "draw_position"], name: "index_raffle_entries_on_raffle_id_and_draw_position", unique: true
    t.index ["raffle_id"], name: "index_raffle_entries_on_raffle_id"
    t.index ["user_id", "raffle_id"], name: "index_raffle_entries_on_user_id_and_raffle_id", unique: true
  end

  create_table "raffles", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "title", null: false
    t.text "description"
    t.text "code"
    t.datetime "starts_at", null: false
    t.integer "run_days", default: 14, null: false
    t.datetime "ends_at", null: false
    t.integer "claim_period_days", default: 3, null: false
    t.boolean "published", default: false, null: false
    t.datetime "start_announced_at"
    t.datetime "last_day_announced_at"
    t.datetime "drawn_at"
    t.uuid "drawn_by_id"
    t.datetime "concluded_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "prize"
    t.jsonb "translations", default: {}, null: false
    t.index ["drawn_by_id"], name: "index_raffles_on_drawn_by_id"
    t.index ["ends_at"], name: "index_raffles_on_ends_at"
    t.index ["published"], name: "index_raffles_on_published"
  end

  create_table "rollups", force: :cascade do |t|
    t.string "name", null: false
    t.string "interval", null: false
    t.datetime "time", precision: nil, null: false
    t.jsonb "dimensions", default: {}, null: false
    t.float "value"
    t.index ["name", "interval", "time", "dimensions"], name: "index_rollups_on_name_and_interval_and_time_and_dimensions", unique: true
  end

  create_table "rsi_request_logs", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "url"
    t.boolean "resolved", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "saved_filters", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.string "path", null: false
    t.string "name", null: false
    t.string "query", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "path", "name"], name: "index_saved_filters_on_user_id_and_path_and_name", unique: true
  end

  create_table "sc_data_unlisted_models", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "identifier", null: false
    t.string "name"
    t.string "first_seen_version", null: false
    t.string "first_seen_environment", null: false
    t.string "last_seen_version", null: false
    t.string "last_seen_environment", null: false
    t.string "manufacturer_code"
    t.uuid "base_model_id"
    t.string "comparison"
    t.string "decision"
    t.uuid "model_id"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "claimed_sc_key", default: false, null: false
    t.string "loadout_name"
    t.index ["base_model_id"], name: "index_sc_data_unlisted_models_on_base_model_id"
    t.index ["decision"], name: "index_sc_data_unlisted_models_on_decision"
    t.index ["identifier"], name: "index_sc_data_unlisted_models_on_identifier", unique: true
    t.index ["model_id"], name: "index_sc_data_unlisted_models_on_model_id"
  end

  create_table "shops", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.uuid "location_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["location_id", "name"], name: "index_shops_on_location_id_and_name", unique: true
    t.index ["location_id"], name: "index_shops_on_location_id"
    t.index ["slug"], name: "index_shops_on_slug", unique: true
  end

  create_table "star_citizen_updates", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "url"
    t.string "title"
    t.string "news_type"
    t.string "news_sub_type"
    t.string "slug"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "supporter_contributions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "name"
    t.integer "amount_cents", null: false
    t.string "currency", default: "EUR", null: false
    t.boolean "anonymous", default: false, null: false
    t.boolean "recurring", default: false, null: false
    t.date "started_at", null: false
    t.date "ended_at"
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "source"
    t.string "patreon_member_id"
    t.integer "source_amount_cents"
    t.string "source_currency"
    t.uuid "user_id"
    t.string "payer_email"
    t.string "kofi_transaction_id"
    t.string "patreon_user_id"
    t.string "claim_key"
    t.string "linked_via"
    t.uuid "fleet_id"
    t.boolean "kofi_subscription", default: false, null: false
    t.index ["fleet_id"], name: "index_supporter_contributions_on_fleet_id", where: "(fleet_id IS NOT NULL)"
    t.index ["kofi_transaction_id"], name: "index_supporter_contributions_on_kofi_transaction_id", unique: true, where: "(kofi_transaction_id IS NOT NULL)"
    t.index ["linked_via"], name: "index_supporter_contributions_on_linked_via", where: "(linked_via IS NOT NULL)"
    t.index ["patreon_member_id"], name: "index_supporter_contributions_on_patreon_member_id", unique: true, where: "(patreon_member_id IS NOT NULL)"
    t.index ["patreon_user_id"], name: "index_supporter_contributions_on_patreon_user_id", where: "(patreon_user_id IS NOT NULL)"
    t.index ["payer_email"], name: "index_supporter_contributions_on_payer_email", where: "(payer_email IS NOT NULL)"
    t.index ["recurring", "ended_at"], name: "index_supporter_contributions_on_recurring_and_ended_at"
    t.index ["started_at"], name: "index_supporter_contributions_on_started_at"
    t.index ["user_id"], name: "index_supporter_contributions_on_user_id"
  end

  create_table "task_forces", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "hangar_group_id"
    t.uuid "vehicle_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["hangar_group_id"], name: "index_task_forces_on_hangar_group_id"
    t.index ["vehicle_id"], name: "index_task_forces_on_vehicle_id"
  end

  create_table "terminals", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "uex_id", null: false
    t.string "name", null: false
    t.string "nickname"
    t.string "display_name"
    t.string "code"
    t.string "star_system"
    t.string "planet"
    t.string "orbit"
    t.string "moon"
    t.string "space_station"
    t.string "city"
    t.string "outpost"
    t.integer "max_container_size"
    t.boolean "has_freight_elevator", default: false, null: false
    t.boolean "has_loading_dock", default: false, null: false
    t.boolean "has_docking_port", default: false, null: false
    t.boolean "player_owned", default: false, null: false
    t.boolean "available", default: true, null: false
    t.string "contact_url"
    t.datetime "source_updated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "location_id"
    t.index ["location_id"], name: "index_terminals_on_location_id"
    t.index ["star_system"], name: "index_terminals_on_star_system"
    t.index ["uex_id"], name: "index_terminals_on_uex_id", unique: true
  end

  create_table "tour_join_requests", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "tour_id", null: false
    t.uuid "user_id", null: false
    t.string "aasm_state", default: "pending", null: false
    t.uuid "decided_by_id"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decided_by_id"], name: "index_tour_join_requests_on_decided_by_id"
    t.index ["tour_id", "user_id"], name: "index_tour_join_requests_on_pending_tour_and_user", unique: true, where: "((aasm_state)::text = 'pending'::text)"
    t.index ["tour_id"], name: "index_tour_join_requests_on_tour_id"
    t.index ["user_id"], name: "index_tour_join_requests_on_user_id"
  end

  create_table "tours", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "created_by_id", null: false
    t.string "title", null: false
    t.string "slug", null: false
    t.text "description"
    t.datetime "starts_at"
    t.string "status", default: "open", null: false
    t.datetime "settled_at"
    t.datetime "cancelled_at"
    t.string "invite_token", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "fleet_id"
    t.string "currency", default: "auec", null: false
    t.datetime "archived_at"
    t.index ["created_by_id", "status"], name: "index_tours_on_created_by_id_and_status"
    t.index ["fleet_id", "status"], name: "index_tours_on_fleet_id_and_status"
    t.index ["invite_token"], name: "index_tours_on_invite_token", unique: true
    t.index ["slug"], name: "index_tours_on_slug", unique: true
  end

  create_table "trade_routes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "commodity_id", null: false
    t.uuid "origin_terminal_id", null: false
    t.uuid "destination_terminal_id", null: false
    t.decimal "price_origin", precision: 15, scale: 2, null: false
    t.decimal "price_destination", precision: 15, scale: 2, null: false
    t.integer "scu_origin", default: 0, null: false
    t.integer "scu_destination", default: 0, null: false
    t.integer "container_sizes_origin", default: [], null: false, array: true
    t.integer "container_sizes_destination", default: [], null: false, array: true
    t.integer "container_sizes", default: [], null: false, array: true
    t.decimal "distance", precision: 10, scale: 2
    t.datetime "origin_price_updated_at"
    t.datetime "destination_price_updated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["commodity_id", "origin_terminal_id", "destination_terminal_id"], name: "index_trade_routes_on_commodity_and_terminals", unique: true
    t.index ["commodity_id"], name: "index_trade_routes_on_commodity_id"
    t.index ["destination_terminal_id"], name: "index_trade_routes_on_destination_terminal_id"
    t.index ["origin_terminal_id"], name: "index_trade_routes_on_origin_terminal_id"
  end

  create_table "upgrade_kits", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_id"
    t.uuid "model_upgrade_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "user_blueprints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "blueprint_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "wanted", default: false, null: false
    t.index ["blueprint_id"], name: "index_user_blueprints_on_blueprint_id"
    t.index ["user_id", "blueprint_id"], name: "index_user_blueprints_on_user_and_blueprint", unique: true
  end

  create_table "user_game_states", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.bigint "uec_balance"
    t.datetime "uec_balance_at"
    t.jsonb "contract"
    t.datetime "contract_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "last_location_id"
    t.datetime "last_location_at"
    t.index ["last_location_id"], name: "index_user_game_states_on_last_location_id"
    t.index ["user_id"], name: "index_user_game_states_on_user_id", unique: true
  end

  create_table "users", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "locale", limit: 255
    t.string "username", limit: 255, default: "", null: false
    t.string "email", limit: 255, default: "", null: false
    t.string "encrypted_password", limit: 255, default: "", null: false
    t.string "reset_password_token", limit: 255
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip", limit: 255
    t.string "last_sign_in_ip", limit: 255
    t.string "confirmation_token", limit: 255
    t.datetime "confirmed_at", precision: nil
    t.datetime "confirmation_sent_at", precision: nil
    t.string "unconfirmed_email", limit: 255
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token", limit: 255
    t.datetime "locked_at", precision: nil
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.boolean "tracking", default: true
    t.boolean "public_hangar", default: true
    t.string "twitch"
    t.string "discord"
    t.string "rsi_handle"
    t.string "youtube"
    t.string "homepage"
    t.string "encrypted_otp_secret"
    t.string "encrypted_otp_secret_iv"
    t.string "encrypted_otp_secret_salt"
    t.integer "consumed_timestep"
    t.boolean "otp_required_for_login"
    t.string "otp_backup_codes", array: true
    t.boolean "public_hangar_loaners", default: false
    t.string "normalized_username"
    t.string "normalized_email"
    t.datetime "hangar_updated_at", precision: nil
    t.string "otp_secret"
    t.boolean "public_wishlist", default: false
    t.boolean "hide_owner", default: false, null: false
    t.datetime "last_active_at"
    t.boolean "tester", default: false
    t.integer "purchased_vehicles_count", default: 0, null: false
    t.integer "wanted_vehicles_count", default: 0, null: false
    t.string "location"
    t.decimal "latitude", precision: 10, scale: 6
    t.decimal "longitude", precision: 10, scale: 6
    t.string "current_system"
    t.string "current_system_code"
    t.boolean "public_hangar_stats", default: false
    t.boolean "password_set_manually", default: false, null: false
    t.boolean "rsi_handle_verified", default: false, null: false
    t.string "date_format", default: "dmy_dots", null: false
    t.string "calendar_feed_token"
    t.integer "inventory_transfer_policy", default: 0, null: false
    t.datetime "transfers_blocked_at"
    t.text "transfers_blocked_reason"
    t.boolean "friends_hangar", default: false, null: false
    t.boolean "friends_hangar_stats", default: false, null: false
    t.boolean "friends_wishlist", default: false, null: false
    t.string "claim_key"
    t.uuid "supported_fleet_id"
    t.boolean "show_online_status", default: true, null: false
    t.string "hangar_default_sort"
    t.string "rsi_verification_token"
    t.string "rsi_verification_status"
    t.datetime "rsi_verification_checked_at"
    t.datetime "rsi_handle_verified_at"
    t.string "rsi_handle_verified_via"
    t.string "rsi_organization_sids", default: [], null: false, array: true
    t.datetime "rsi_organizations_checked_at"
    t.datetime "rsi_organizations_attempted_at"
    t.uuid "current_location_id"
    t.string "hangar_share_token"
    t.boolean "maintainer", default: false, null: false
    t.string "display_name"
    t.boolean "supporter_listed"
    t.integer "rsi_buyback_tokens"
    t.integer "active_week_streak", default: 0, null: false
    t.date "last_active_week"
    t.decimal "rsi_store_credit", precision: 15, scale: 2
    t.boolean "new_vehicles_public", default: true, null: false
    t.uuid "default_outfit_id"
    t.integer "avatar_source", default: 0, null: false
    t.uuid "character_avatar_outfit_id"
    t.boolean "public_character_face", default: false, null: false
    t.boolean "public_fleet_awards", default: false, null: false
    t.index "lower((email)::text)", name: "index_users_on_lower_email"
    t.index "lower((rsi_handle)::text)", name: "index_users_on_verified_rsi_handle", unique: true, where: "rsi_handle_verified"
    t.index "lower((username)::text)", name: "index_users_on_lower_username"
    t.index ["calendar_feed_token"], name: "index_users_on_calendar_feed_token", unique: true
    t.index ["claim_key"], name: "index_users_on_claim_key", unique: true, where: "(claim_key IS NOT NULL)"
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["current_location_id"], name: "index_users_on_current_location_id"
    t.index ["default_outfit_id"], name: "index_users_on_default_outfit_id"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["hangar_share_token"], name: "index_users_on_hangar_share_token", unique: true
    t.index ["id"], name: "index_users_on_id_where_not_tracking", where: "(tracking = false)"
    t.index ["last_active_at"], name: "index_users_on_last_active_at"
    t.index ["normalized_email"], name: "index_users_on_normalized_email"
    t.index ["normalized_username"], name: "index_users_on_normalized_username"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["supported_fleet_id"], name: "index_users_on_supported_fleet_id", where: "(supported_fleet_id IS NOT NULL)"
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  create_table "vehicle_loadout_items", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vehicle_loadout_id", null: false
    t.string "slot_path", null: false
    t.string "item_type", null: false
    t.uuid "item_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "blueprint_id"
    t.jsonb "crafted_qualities", default: {}, null: false
    t.index ["blueprint_id"], name: "index_vehicle_loadout_items_on_blueprint_id"
    t.index ["item_type", "item_id"], name: "index_vehicle_loadout_items_on_item"
    t.index ["vehicle_loadout_id", "slot_path"], name: "index_vehicle_loadout_items_on_loadout_and_slot_path", unique: true
  end

  create_table "vehicle_loadouts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vehicle_id"
    t.string "name", null: false
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "url"
    t.string "kind", default: "link", null: false
    t.boolean "public", default: false, null: false
    t.jsonb "power_presets", default: [], null: false
    t.uuid "user_id"
    t.uuid "model_id"
    t.string "sc_key"
    t.string "sc_version"
    t.string "sc_ref"
    t.boolean "listed", default: false, null: false
    t.uuid "model_paint_id"
    t.index ["model_id"], name: "index_vehicle_loadouts_on_model_id"
    t.index ["model_id"], name: "index_vehicle_loadouts_on_model_id_when_listed", where: "listed"
    t.index ["model_paint_id"], name: "index_vehicle_loadouts_on_model_paint_id"
    t.index ["sc_key"], name: "index_vehicle_loadouts_on_sc_key", unique: true
    t.index ["sc_ref"], name: "index_vehicle_loadouts_on_sc_ref"
    t.index ["user_id", "model_id", "name"], name: "index_vehicle_loadouts_on_user_id_and_model_id_and_name", unique: true
  end

  create_table "vehicle_log_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vehicle_id", null: false
    t.string "title", null: false
    t.text "body"
    t.datetime "logged_at", null: false
    t.boolean "public", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "source", default: 0, null: false
    t.uuid "external_id"
    t.integer "channel"
    t.jsonb "data"
    t.index ["source"], name: "index_vehicle_log_entries_on_source", where: "(source <> 0)"
    t.index ["vehicle_id", "external_id"], name: "index_vehicle_log_entries_on_vehicle_id_and_external_id", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["vehicle_id", "logged_at"], name: "index_vehicle_log_entries_on_vehicle_id_and_logged_at"
  end

  create_table "vehicle_modules", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_module_id"
    t.uuid "vehicle_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "rsi_pledge_id"
    t.datetime "rsi_pledge_synced_at"
    t.index ["model_module_id"], name: "index_vehicle_modules_on_model_module_id"
    t.index ["vehicle_id"], name: "index_vehicle_modules_on_vehicle_id"
  end

  create_table "vehicle_paints", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "vehicle_id", null: false
    t.uuid "model_paint_id", null: false
    t.string "rsi_pledge_id"
    t.datetime "rsi_pledge_synced_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["model_paint_id"], name: "index_vehicle_paints_on_model_paint_id"
    t.index ["vehicle_id", "model_paint_id"], name: "index_vehicle_paints_on_vehicle_id_and_model_paint_id", unique: true
    t.index ["vehicle_id"], name: "index_vehicle_paints_on_vehicle_id"
  end

  create_table "vehicle_upgrades", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "model_upgrade_id"
    t.uuid "vehicle_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "rsi_pledge_id"
    t.datetime "rsi_pledge_synced_at"
    t.index ["model_upgrade_id"], name: "index_vehicle_upgrades_on_model_upgrade_id"
    t.index ["vehicle_id"], name: "index_vehicle_upgrades_on_vehicle_id"
  end

  create_table "vehicles", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "model_id"
    t.string "name", limit: 255
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.boolean "sale_notify", default: false
    t.boolean "flagship", default: false
    t.boolean "name_visible", default: false
    t.boolean "public", default: false
    t.uuid "vehicle_id"
    t.boolean "loaner", default: false
    t.boolean "hidden", default: false
    t.boolean "notify", default: true
    t.string "serial"
    t.string "alternative_names"
    t.uuid "module_package_id"
    t.boolean "wanted", default: false
    t.integer "bought_via", default: 0
    t.string "rsi_pledge_id"
    t.datetime "rsi_pledge_synced_at"
    t.string "slug"
    t.boolean "bundled", default: false, null: false
    t.text "rank", collation: "C"
    t.boolean "log_entries_public_by_default", default: false, null: false
    t.integer "public_log_entries_count", default: 0, null: false
    t.string "location"
    t.uuid "location_id"
    t.text "dedication"
    t.date "launched_on"
    t.string "launch_port"
    t.uuid "launch_port_location_id"
    t.string "affiliation"
    t.string "operations_group"
    t.string "plaque_style"
    t.string "plaque_captain"
    t.boolean "hidden_by_user", default: false, null: false
    t.string "picture_type"
    t.uuid "picture_id"
    t.text "dedication_verse"
    t.decimal "rsi_pledge_melt_value", precision: 15, scale: 2
    t.boolean "rsi_pledge_meltable"
    t.integer "rsi_pledge_item_count"
    t.string "plaque_locale"
    t.string "rsi_pledge_name"
    t.boolean "rsi_pledge_lifetime_insurance"
    t.integer "rsi_pledge_insurance_months"
    t.jsonb "snub_craft_swaps"
    t.datetime "location_synced_at"
    t.uuid "active_loadout_id"
    t.index ["active_loadout_id"], name: "index_vehicles_on_active_loadout_id"
    t.index ["hidden", "loaner", "wanted"], name: "index_vehicles_on_hidden_and_loaner_and_wanted"
    t.index ["launch_port_location_id"], name: "index_vehicles_on_launch_port_location_id"
    t.index ["location_id"], name: "index_vehicles_on_location_id"
    t.index ["model_id", "id"], name: "index_vehicles_on_model_id_and_id"
    t.index ["picture_type", "picture_id"], name: "index_vehicles_on_picture"
    t.index ["serial", "user_id"], name: "index_vehicles_on_serial_and_user_id", unique: true
    t.index ["user_id", "rank"], name: "index_vehicles_on_user_id_and_rank", unique: true
    t.index ["user_id"], name: "index_vehicles_on_user_id"
    t.index ["vehicle_id", "bundled"], name: "index_vehicles_on_vehicle_id_and_bundled"
  end

  create_table "versions", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "item_type", null: false
    t.uuid "item_id", null: false
    t.string "event", null: false
    t.string "whodunnit"
    t.text "old_object"
    t.datetime "created_at", precision: nil
    t.text "old_object_changes"
    t.json "object"
    t.json "object_changes"
    t.uuid "author_id"
    t.string "reason"
    t.text "reason_description"
    t.index ["created_at"], name: "index_versions_on_created_at_where_authored", order: :desc, where: "(author_id IS NOT NULL)"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "videos", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "url"
    t.integer "video_type"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "model_id"
    t.index ["model_id"], name: "index_videos_on_model_id"
  end

  create_table "youtube_updates", id: :uuid, default: -> { "public.gen_random_uuid()" }, force: :cascade do |t|
    t.string "video_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "admin_api_tokens", "admin_users", on_delete: :cascade
  add_foreign_key "admin_notifications", "admin_users", on_delete: :cascade
  add_foreign_key "announcement_deliveries", "announcements", on_delete: :cascade
  add_foreign_key "announcements", "admin_users"
  add_foreign_key "beacon_fleets", "beacons", on_delete: :cascade
  add_foreign_key "beacon_fleets", "fleets", on_delete: :cascade
  add_foreign_key "beacon_responses", "beacons", on_delete: :cascade
  add_foreign_key "beacon_responses", "users"
  add_foreign_key "beacons", "users"
  add_foreign_key "blueprint_builds", "blueprints", on_delete: :cascade
  add_foreign_key "blueprint_cost_modifiers", "blueprint_cost_slots", on_delete: :cascade
  add_foreign_key "blueprint_cost_options", "blueprint_cost_slots", on_delete: :cascade
  add_foreign_key "blueprint_cost_options", "commodities", on_delete: :nullify
  add_foreign_key "blueprint_cost_slots", "blueprint_builds", on_delete: :cascade
  add_foreign_key "blueprint_sources", "blueprint_builds", on_delete: :cascade
  add_foreign_key "buyback_pledges", "users", on_delete: :cascade
  add_foreign_key "cargo_container_commodities", "cargo_containers"
  add_foreign_key "cargo_container_commodities", "commodities"
  add_foreign_key "cargo_hold_container_capacities", "cargo_holds"
  add_foreign_key "cart_items", "carts", on_delete: :cascade
  add_foreign_key "cart_items", "item_prices", on_delete: :nullify
  add_foreign_key "carts", "users", on_delete: :cascade
  add_foreign_key "character_faces", "users", on_delete: :cascade
  add_foreign_key "commodities", "commodities", column: "refines_into_id", on_delete: :nullify
  add_foreign_key "commodity_builds", "commodities", on_delete: :cascade
  add_foreign_key "component_build_changes", "components", on_delete: :cascade
  add_foreign_key "component_builds", "components", on_delete: :cascade
  add_foreign_key "component_hardpoint_transforms", "components", on_delete: :cascade
  add_foreign_key "deposit_builds", "deposits", on_delete: :cascade
  add_foreign_key "deposit_ores", "deposit_builds", on_delete: :cascade
  add_foreign_key "deposit_ores", "ores", on_delete: :cascade
  add_foreign_key "deposit_spawns", "deposit_builds", on_delete: :cascade
  add_foreign_key "deposit_spawns", "locations", on_delete: :nullify
  add_foreign_key "discord_member_reads", "fleets"
  add_foreign_key "dock_additions", "docks", on_delete: :cascade
  add_foreign_key "dock_additions", "models", on_delete: :cascade
  add_foreign_key "dock_capacities", "docks"
  add_foreign_key "enemies", "users"
  add_foreign_key "equipment_attachments", "equipment", column: "attachment_id", on_delete: :cascade
  add_foreign_key "equipment_attachments", "equipment_builds", on_delete: :cascade
  add_foreign_key "equipment_builds", "equipment", on_delete: :cascade
  add_foreign_key "faction_builds", "factions", on_delete: :cascade
  add_foreign_key "faction_ladders", "faction_builds", on_delete: :cascade
  add_foreign_key "feature_flag_changes", "admin_users", on_delete: :nullify
  add_foreign_key "feature_flag_changes", "users", on_delete: :nullify
  add_foreign_key "feedback_replies", "admin_users", on_delete: :nullify
  add_foreign_key "feedback_replies", "feedbacks", on_delete: :cascade
  add_foreign_key "feedbacks", "admin_users", column: "resolved_by_id", on_delete: :nullify
  add_foreign_key "feedbacks", "users", on_delete: :cascade
  add_foreign_key "fleet_alliances", "fleets", column: "addressee_id", on_delete: :cascade
  add_foreign_key "fleet_alliances", "fleets", column: "requester_id", on_delete: :cascade
  add_foreign_key "fleet_announcements", "fleets"
  add_foreign_key "fleet_announcements", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "fleet_award_tracks", "fleets", on_delete: :cascade
  add_foreign_key "fleet_awards", "fleet_award_tracks", on_delete: :cascade
  add_foreign_key "fleet_awards", "fleets", on_delete: :cascade
  add_foreign_key "fleet_contract_assignments", "fleet_contracts", on_delete: :cascade
  add_foreign_key "fleet_contract_assignments", "users", column: "approved_by_id", on_delete: :nullify
  add_foreign_key "fleet_contract_assignments", "users", on_delete: :cascade
  add_foreign_key "fleet_contract_items", "blueprints", column: "crafted_blueprint_id", on_delete: :restrict
  add_foreign_key "fleet_contract_items", "fleet_contracts", on_delete: :cascade
  add_foreign_key "fleet_contracts", "fleet_inventories", column: "destination_fleet_inventory_id", on_delete: :nullify
  add_foreign_key "fleet_contracts", "fleet_inventories", column: "source_fleet_inventory_id", on_delete: :nullify
  add_foreign_key "fleet_contracts", "fleets"
  add_foreign_key "fleet_contracts", "game_missions"
  add_foreign_key "fleet_contracts", "inventories", column: "destination_inventory_id", on_delete: :nullify
  add_foreign_key "fleet_contracts", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "fleet_discord_role_holders", "fleets"
  add_foreign_key "fleet_discord_role_holders", "users"
  add_foreign_key "fleet_event_admins", "fleet_events"
  add_foreign_key "fleet_event_admins", "users"
  add_foreign_key "fleet_event_occurrence_states", "fleet_events"
  add_foreign_key "fleet_event_occurrence_states", "locations", column: "meetup_location_id", on_delete: :nullify
  add_foreign_key "fleet_event_occurrence_states", "locations", on_delete: :nullify
  add_foreign_key "fleet_event_ship_models", "fleet_event_ships", on_delete: :cascade
  add_foreign_key "fleet_event_ship_models", "models", on_delete: :cascade
  add_foreign_key "fleet_event_ships", "fleet_event_teams"
  add_foreign_key "fleet_event_ships", "mission_ships", column: "source_ship_id", on_delete: :nullify
  add_foreign_key "fleet_event_ships", "models"
  add_foreign_key "fleet_event_ships", "vehicles", on_delete: :nullify
  add_foreign_key "fleet_event_signups", "fleet_event_slots", on_delete: :cascade
  add_foreign_key "fleet_event_signups", "fleet_events"
  add_foreign_key "fleet_event_signups", "fleet_memberships"
  add_foreign_key "fleet_event_signups", "vehicles", on_delete: :nullify
  add_foreign_key "fleet_event_slot_candidates", "fleet_event_slots", on_delete: :cascade
  add_foreign_key "fleet_event_slot_candidates", "fleet_memberships", on_delete: :cascade
  add_foreign_key "fleet_event_slot_candidates", "fleet_squadron_memberships", on_delete: :cascade
  add_foreign_key "fleet_event_slot_candidates", "vehicles", on_delete: :nullify
  add_foreign_key "fleet_event_slot_required_awards", "fleet_awards", on_delete: :cascade
  add_foreign_key "fleet_event_slot_required_awards", "fleet_event_slots", on_delete: :cascade
  add_foreign_key "fleet_event_slots", "mission_slots", column: "source_slot_id", on_delete: :nullify
  add_foreign_key "fleet_event_slots", "model_positions"
  add_foreign_key "fleet_event_teams", "fleet_events"
  add_foreign_key "fleet_event_teams", "fleet_squadron_flights", column: "source_flight_id", on_delete: :nullify
  add_foreign_key "fleet_event_teams", "fleet_squadrons", on_delete: :nullify
  add_foreign_key "fleet_event_teams", "fleet_task_forces", column: "source_task_force_id", on_delete: :nullify
  add_foreign_key "fleet_event_teams", "mission_teams", column: "source_team_id", on_delete: :nullify
  add_foreign_key "fleet_events", "fleet_events", column: "split_from_id", on_delete: :nullify
  add_foreign_key "fleet_events", "fleets"
  add_foreign_key "fleet_events", "locations", column: "meetup_location_id", on_delete: :nullify
  add_foreign_key "fleet_events", "locations", on_delete: :nullify
  add_foreign_key "fleet_events", "missions"
  add_foreign_key "fleet_events", "users", column: "created_by_id"
  add_foreign_key "fleet_fid_claims", "fleets", column: "claimant_id", on_delete: :cascade
  add_foreign_key "fleet_fid_claims", "fleets", column: "holder_id", on_delete: :nullify
  add_foreign_key "fleet_handbook_pages", "fleet_awards", column: "min_fleet_award_id"
  add_foreign_key "fleet_handbook_pages", "fleet_roles", column: "min_fleet_role_id"
  add_foreign_key "fleet_handbook_pages", "fleets", on_delete: :cascade
  add_foreign_key "fleet_handbook_pages", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "fleet_inventories", "fleets"
  add_foreign_key "fleet_inventories", "locations", on_delete: :nullify
  add_foreign_key "fleet_inventories", "users", column: "managed_by"
  add_foreign_key "fleet_inventory_items", "blueprints", column: "crafted_blueprint_id", on_delete: :restrict
  add_foreign_key "fleet_inventory_items", "fleet_contracts", on_delete: :nullify
  add_foreign_key "fleet_inventory_items", "fleet_inventories"
  add_foreign_key "fleet_inventory_items", "fleet_inventory_positions", on_delete: :restrict
  add_foreign_key "fleet_inventory_items", "inventory_transfers", on_delete: :nullify
  add_foreign_key "fleet_inventory_items", "users", column: "added_by"
  add_foreign_key "fleet_inventory_items", "users", column: "fleet_contract_contributor_id", on_delete: :nullify
  add_foreign_key "fleet_inventory_items", "users", column: "holder_id", on_delete: :nullify
  add_foreign_key "fleet_inventory_items", "users", column: "member_id"
  add_foreign_key "fleet_inventory_positions", "fleet_inventories", on_delete: :cascade
  add_foreign_key "fleet_membership_awards", "fleet_award_tracks", on_delete: :cascade
  add_foreign_key "fleet_membership_awards", "fleet_awards", on_delete: :cascade
  add_foreign_key "fleet_membership_awards", "fleet_memberships", on_delete: :cascade
  add_foreign_key "fleet_membership_awards", "users", column: "awarded_by_id", on_delete: :nullify
  add_foreign_key "fleet_memberships", "fleet_roles"
  add_foreign_key "fleet_notification_settings", "fleets"
  add_foreign_key "fleet_roles", "fleets"
  add_foreign_key "fleet_shopping_list_items", "fleet_shopping_lists", on_delete: :cascade
  add_foreign_key "fleet_shopping_lists", "fleets", on_delete: :cascade
  add_foreign_key "fleet_squadron_assignments", "fleet_squadrons"
  add_foreign_key "fleet_squadron_flights", "fleet_squadrons", on_delete: :cascade
  add_foreign_key "fleet_squadron_membership_vehicles", "fleet_squadron_memberships", on_delete: :cascade
  add_foreign_key "fleet_squadron_membership_vehicles", "vehicles", on_delete: :cascade
  add_foreign_key "fleet_squadron_memberships", "fleet_memberships"
  add_foreign_key "fleet_squadron_memberships", "fleet_squadron_roles"
  add_foreign_key "fleet_squadron_memberships", "fleet_squadrons"
  add_foreign_key "fleet_squadron_memberships", "hangar_groups", on_delete: :nullify
  add_foreign_key "fleet_squadron_requests", "fleet_memberships"
  add_foreign_key "fleet_squadron_requests", "fleet_squadrons"
  add_foreign_key "fleet_squadron_roles", "fleets"
  add_foreign_key "fleet_squadron_ship_requests", "fleet_memberships", column: "requested_by_id", on_delete: :nullify
  add_foreign_key "fleet_squadron_ship_requests", "fleet_squadron_memberships", on_delete: :cascade
  add_foreign_key "fleet_squadron_ship_requests", "vehicles", on_delete: :cascade
  add_foreign_key "fleet_squadrons", "fleets"
  add_foreign_key "fleet_subscriptions", "fleets", on_delete: :cascade
  add_foreign_key "fleet_subscriptions", "supporter_contributions", on_delete: :nullify
  add_foreign_key "fleet_task_force_vehicles", "fleet_memberships", column: "requested_by_id", on_delete: :nullify
  add_foreign_key "fleet_task_force_vehicles", "fleet_task_forces", on_delete: :cascade
  add_foreign_key "fleet_task_force_vehicles", "fleets", on_delete: :cascade
  add_foreign_key "fleet_task_force_vehicles", "vehicles", on_delete: :cascade
  add_foreign_key "fleet_task_forces", "fleets", on_delete: :cascade
  add_foreign_key "fleet_task_forces", "locations", column: "home_location_id", on_delete: :nullify
  add_foreign_key "fleet_vehicles", "vehicles", on_delete: :cascade
  add_foreign_key "fleetchart_layouts", "users"
  add_foreign_key "fleets", "locations", column: "headquarters_location_id", on_delete: :nullify
  add_foreign_key "friendships", "users", column: "addressee_id", on_delete: :cascade
  add_foreign_key "friendships", "users", column: "requester_id", on_delete: :cascade
  add_foreign_key "game_mission_builds", "game_missions", on_delete: :cascade
  add_foreign_key "game_mission_hand_ins", "game_mission_builds", on_delete: :cascade
  add_foreign_key "game_mission_locations", "game_missions", on_delete: :cascade
  add_foreign_key "game_mission_locations", "locations", on_delete: :cascade
  add_foreign_key "game_mission_prerequisites", "game_mission_builds", on_delete: :cascade
  add_foreign_key "game_mission_rewards", "game_mission_builds", on_delete: :cascade
  add_foreign_key "hangar_plan_acquisitions", "hangar_plan_acquisitions", column: "bundled_with_id", on_delete: :cascade
  add_foreign_key "hangar_plan_acquisitions", "hangar_plan_candidates", on_delete: :cascade
  add_foreign_key "hangar_plan_acquisitions", "hangar_plan_slots", on_delete: :cascade
  add_foreign_key "hangar_plan_acquisitions", "hangar_plans", on_delete: :cascade
  add_foreign_key "hangar_plan_candidates", "hangar_plan_slots", on_delete: :cascade
  add_foreign_key "hangar_plan_candidates", "model_paints", on_delete: :nullify
  add_foreign_key "hangar_plan_candidates", "models"
  add_foreign_key "hangar_plan_melts", "hangar_plans", on_delete: :cascade
  add_foreign_key "hangar_plan_slots", "hangar_plans", on_delete: :cascade
  add_foreign_key "hangar_plan_upgrade_steps", "hangar_plan_acquisitions", on_delete: :cascade
  add_foreign_key "hangar_plan_upgrade_steps", "hangar_plans", on_delete: :cascade
  add_foreign_key "hangar_plan_vehicle_marks", "hangar_plans", on_delete: :cascade
  add_foreign_key "hangar_plans", "users"
  add_foreign_key "hangar_pledge_item_model_paints", "hangar_pledge_items", on_delete: :cascade
  add_foreign_key "hangar_pledge_item_model_paints", "model_paints", on_delete: :cascade
  add_foreign_key "hangar_pledge_items", "components", on_delete: :nullify
  add_foreign_key "hangar_pledge_items", "equipment", on_delete: :nullify
  add_foreign_key "hangar_pledge_items", "users", on_delete: :cascade
  add_foreign_key "hardpoint_builds", "hardpoints", on_delete: :cascade
  add_foreign_key "hardpoints", "components"
  add_foreign_key "imports", "admin_users"
  add_foreign_key "imports", "hangar_groups", column: "unmatched_hangar_group_id", on_delete: :nullify
  add_foreign_key "imports", "hangar_groups", on_delete: :nullify
  add_foreign_key "inventories", "locations", on_delete: :nullify
  add_foreign_key "inventories", "vehicles", on_delete: :nullify
  add_foreign_key "inventory_items", "blueprints", column: "crafted_blueprint_id", on_delete: :restrict
  add_foreign_key "inventory_items", "fleet_contracts", on_delete: :nullify
  add_foreign_key "inventory_items", "inventories"
  add_foreign_key "inventory_items", "inventory_positions", on_delete: :restrict
  add_foreign_key "inventory_items", "inventory_transfers", on_delete: :nullify
  add_foreign_key "inventory_items", "users", column: "fleet_contract_contributor_id", on_delete: :nullify
  add_foreign_key "inventory_positions", "inventories", on_delete: :cascade
  add_foreign_key "inventory_transfer_reports", "admin_users", column: "reviewed_by_id", on_delete: :nullify
  add_foreign_key "inventory_transfer_reports", "fleets", on_delete: :cascade
  add_foreign_key "inventory_transfer_reports", "inventory_transfers", on_delete: :cascade
  add_foreign_key "inventory_transfer_reports", "users", column: "reporter_id", on_delete: :nullify
  add_foreign_key "inventory_transfer_rules", "fleets", column: "subject_fleet_id", on_delete: :cascade
  add_foreign_key "inventory_transfer_rules", "fleets", on_delete: :cascade
  add_foreign_key "inventory_transfer_rules", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "inventory_transfer_rules", "users", column: "subject_user_id", on_delete: :cascade
  add_foreign_key "inventory_transfer_rules", "users", on_delete: :cascade
  add_foreign_key "inventory_transfers", "fleet_contracts", on_delete: :nullify
  add_foreign_key "inventory_transfers", "fleet_inventories", column: "destination_fleet_inventory_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "fleet_inventories", column: "source_fleet_inventory_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "fleets", column: "recipient_fleet_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "inventories", column: "destination_inventory_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "inventories", column: "source_inventory_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "users", column: "fleet_contract_contributor_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "users", column: "initiated_by_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "users", column: "recipient_id", on_delete: :nullify
  add_foreign_key "inventory_transfers", "users", column: "resolved_by_id", on_delete: :nullify
  add_foreign_key "item_prices", "shops", on_delete: :nullify
  add_foreign_key "item_prices", "terminals", on_delete: :nullify
  add_foreign_key "location_builds", "locations", on_delete: :cascade
  add_foreign_key "location_surfaces", "locations"
  add_foreign_key "locations", "locations", column: "map_parent_id", on_delete: :nullify
  add_foreign_key "locations", "locations", column: "parent_id", on_delete: :nullify
  add_foreign_key "locations", "locations", column: "system_id", on_delete: :nullify
  add_foreign_key "manufacturers", "locations", column: "shipyard_location_id", on_delete: :nullify
  add_foreign_key "markdown_images", "users", on_delete: :nullify
  add_foreign_key "marker_fleets", "fleets", on_delete: :cascade
  add_foreign_key "marker_fleets", "markers", on_delete: :cascade
  add_foreign_key "markers", "locations", on_delete: :nullify
  add_foreign_key "markers", "users"
  add_foreign_key "mission_ship_models", "mission_ships", on_delete: :cascade
  add_foreign_key "mission_ship_models", "models", on_delete: :cascade
  add_foreign_key "mission_ships", "mission_teams"
  add_foreign_key "mission_ships", "models"
  add_foreign_key "mission_ships", "vehicles", on_delete: :nullify
  add_foreign_key "mission_slot_candidates", "fleet_memberships", on_delete: :cascade
  add_foreign_key "mission_slot_candidates", "fleet_squadron_memberships", on_delete: :cascade
  add_foreign_key "mission_slot_candidates", "mission_slots", on_delete: :cascade
  add_foreign_key "mission_slot_candidates", "vehicles", on_delete: :nullify
  add_foreign_key "mission_slots", "model_positions"
  add_foreign_key "mission_teams", "fleet_squadron_flights", column: "source_flight_id", on_delete: :nullify
  add_foreign_key "mission_teams", "fleet_squadron_flights", on_delete: :cascade
  add_foreign_key "mission_teams", "fleet_squadrons", on_delete: :nullify
  add_foreign_key "mission_teams", "fleet_task_forces", column: "source_task_force_id", on_delete: :nullify
  add_foreign_key "mission_teams", "fleet_task_forces", on_delete: :cascade
  add_foreign_key "mission_teams", "missions"
  add_foreign_key "missions", "fleets"
  add_foreign_key "missions", "users", column: "created_by_id"
  add_foreign_key "model_build_changes", "models", on_delete: :cascade
  add_foreign_key "model_builds", "models", on_delete: :cascade
  add_foreign_key "model_hardpoint_transforms", "models", on_delete: :cascade
  add_foreign_key "model_loaners", "model_modules", on_delete: :nullify
  add_foreign_key "model_module_builds", "model_modules", on_delete: :cascade
  add_foreign_key "model_paints", "components", on_delete: :nullify
  add_foreign_key "model_positions", "hardpoints", on_delete: :nullify
  add_foreign_key "model_positions", "models"
  add_foreign_key "model_sales", "models", on_delete: :cascade
  add_foreign_key "model_snub_crafts", "model_modules", on_delete: :nullify
  add_foreign_key "models", "models", column: "command_module_id", on_delete: :nullify
  add_foreign_key "notification_preferences", "users"
  add_foreign_key "notifications", "users"
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_grants", "users", column: "resource_owner_id"
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "users", column: "resource_owner_id"
  add_foreign_key "oauth_openid_requests", "oauth_access_grants", column: "access_grant_id", on_delete: :cascade
  add_foreign_key "omniauth_connections", "users"
  add_foreign_key "ore_builds", "ores", on_delete: :cascade
  add_foreign_key "ores", "commodities", on_delete: :nullify
  add_foreign_key "outfit_items", "equipment"
  add_foreign_key "outfit_items", "outfits", on_delete: :cascade
  add_foreign_key "outfit_stored_items", "equipment"
  add_foreign_key "outfit_stored_items", "outfits", on_delete: :cascade
  add_foreign_key "outfits", "character_faces", on_delete: :nullify
  add_foreign_key "outfits", "users"
  add_foreign_key "payout_entries", "payout_ledgers"
  add_foreign_key "payout_entries", "payout_participants"
  add_foreign_key "payout_entries", "users", column: "recorded_by_id"
  add_foreign_key "payout_entries", "users", column: "reviewed_by_id"
  add_foreign_key "payout_ledgers", "users", column: "settled_by_id"
  add_foreign_key "payout_participants", "fleets"
  add_foreign_key "payout_participants", "payout_ledgers"
  add_foreign_key "payout_participants", "users"
  add_foreign_key "payout_participants", "users", column: "added_by_id"
  add_foreign_key "payout_transfers", "payout_ledgers"
  add_foreign_key "payout_transfers", "payout_participants", column: "from_participant_id"
  add_foreign_key "payout_transfers", "payout_participants", column: "to_participant_id"
  add_foreign_key "payout_transfers", "users", column: "confirmed_by_id"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "raffle_entries", "raffles", on_delete: :cascade
  add_foreign_key "raffle_entries", "users", on_delete: :nullify
  add_foreign_key "raffles", "admin_users", column: "drawn_by_id", on_delete: :nullify
  add_foreign_key "saved_filters", "users"
  add_foreign_key "sc_data_unlisted_models", "models", column: "base_model_id", on_delete: :nullify
  add_foreign_key "sc_data_unlisted_models", "models", on_delete: :nullify
  add_foreign_key "shops", "locations", on_delete: :cascade
  add_foreign_key "supporter_contributions", "fleets", on_delete: :nullify
  add_foreign_key "supporter_contributions", "users"
  add_foreign_key "task_forces", "vehicles", on_delete: :cascade
  add_foreign_key "terminals", "locations", on_delete: :nullify
  add_foreign_key "tour_join_requests", "tours", on_delete: :cascade
  add_foreign_key "tour_join_requests", "users", column: "decided_by_id", on_delete: :nullify
  add_foreign_key "tour_join_requests", "users", on_delete: :cascade
  add_foreign_key "tours", "fleets"
  add_foreign_key "tours", "users", column: "created_by_id"
  add_foreign_key "trade_routes", "commodities", on_delete: :cascade
  add_foreign_key "trade_routes", "terminals", column: "destination_terminal_id", on_delete: :cascade
  add_foreign_key "trade_routes", "terminals", column: "origin_terminal_id", on_delete: :cascade
  add_foreign_key "user_blueprints", "blueprints", on_delete: :cascade
  add_foreign_key "user_blueprints", "users", on_delete: :cascade
  add_foreign_key "user_game_states", "locations", column: "last_location_id", on_delete: :nullify
  add_foreign_key "user_game_states", "users", on_delete: :cascade
  add_foreign_key "users", "fleets", column: "supported_fleet_id", on_delete: :nullify
  add_foreign_key "users", "locations", column: "current_location_id", on_delete: :nullify
  add_foreign_key "users", "outfits", column: "default_outfit_id", on_delete: :nullify
  add_foreign_key "vehicle_loadout_items", "blueprints", on_delete: :nullify
  add_foreign_key "vehicle_loadout_items", "vehicle_loadouts", on_delete: :cascade
  add_foreign_key "vehicle_loadouts", "model_paints", on_delete: :nullify
  add_foreign_key "vehicle_loadouts", "models"
  add_foreign_key "vehicle_loadouts", "users"
  add_foreign_key "vehicle_log_entries", "vehicles", on_delete: :cascade
  add_foreign_key "vehicle_paints", "model_paints", on_delete: :cascade
  add_foreign_key "vehicle_paints", "vehicles", on_delete: :cascade
  add_foreign_key "vehicles", "locations", column: "launch_port_location_id", on_delete: :nullify
  add_foreign_key "vehicles", "locations", on_delete: :nullify
  add_foreign_key "vehicles", "vehicle_loadouts", column: "active_loadout_id", on_delete: :nullify
end
