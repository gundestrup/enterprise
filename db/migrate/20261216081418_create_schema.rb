# The whole database as it was on 16 December 2026, in place of the 78 migrations
# that led there. It has the number of the last of them, so a database that ran
# those skips this one.
class CreateSchema < ActiveRecord::Migration[8.1]
  def up
    create_table "action_text_rich_texts" do |t|
      t.string "name", null: false
      t.text "body"
      t.string "record_type", null: false
      t.bigint "record_id", null: false
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false
      t.index [ "record_type", "record_id", "name" ], name: "index_action_text_rich_texts_uniqueness", unique: true
    end

    create_table "active_storage_attachments" do |t|
      t.string "name", null: false
      t.string "record_type", null: false
      t.bigint "record_id", null: false
      t.bigint "blob_id", null: false
      t.datetime "created_at", null: false
      t.index [ "blob_id" ], name: "index_active_storage_attachments_on_blob_id"
      t.index [ "record_type", "record_id", "name", "blob_id" ], name: "index_active_storage_attachments_uniqueness", unique: true
    end

    create_table "active_storage_blobs" do |t|
      t.string "key", null: false
      t.string "filename", null: false
      t.string "content_type"
      t.text "metadata"
      t.string "service_name", null: false
      t.bigint "byte_size", null: false
      t.string "checksum"
      t.datetime "created_at", null: false
      t.index [ "key" ], name: "index_active_storage_blobs_on_key", unique: true
    end

    create_table "active_storage_variant_records" do |t|
      t.bigint "blob_id", null: false
      t.string "variation_digest", null: false
      t.index [ "blob_id", "variation_digest" ], name: "index_active_storage_variant_records_uniqueness", unique: true
    end

    create_table "categories" do |t|
      t.string "name", collation: "NOCASE"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.integer "recipes_count", default: 0, null: false
      t.datetime "deleted_at"
      t.string "slug", null: false
      t.text "description"
      t.integer "recipes_active_count", default: 0, null: false
      t.index [ "created_at" ], name: "index_categories_on_created_at"
      t.index [ "deleted_at" ], name: "index_categories_on_deleted_at"
      t.index [ "name" ], name: "index_categories_on_name", unique: true
      t.index [ "recipes_active_count" ], name: "index_categories_on_recipes_active_count"
      t.index [ "slug" ], name: "index_categories_on_slug", unique: true
    end

    create_table "feeds" do |t|
      t.string "name", collation: "NOCASE"
      t.text "description"
      t.string "link"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.integer "position", null: false
      t.index [ "position" ], name: "index_feeds_on_position", unique: true
    end

    create_table "friendly_id_slugs" do |t|
      t.string "slug", null: false
      t.integer "sluggable_id", null: false
      t.string "sluggable_type", limit: 50
      t.string "scope"
      t.datetime "created_at"
      t.index [ "slug", "sluggable_type", "scope" ], name: "index_friendly_id_slugs_on_slug_and_sluggable_type_and_scope", unique: true
      t.index [ "slug", "sluggable_type" ], name: "index_friendly_id_slugs_on_slug_and_sluggable_type"
      t.index [ "sluggable_type", "sluggable_id" ], name: "index_friendly_id_slugs_on_sluggable_type_and_sluggable_id"
    end

    create_table "ingredients" do |t|
      t.string "name", collation: "NOCASE"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.string "weight"
      t.string "slug"
      t.datetime "deleted_at"
      t.integer "recipes_count", default: 0, null: false
      t.integer "recipes_active_count", default: 0, null: false
      t.index [ "deleted_at" ], name: "index_ingredients_on_deleted_at"
      t.index [ "name" ], name: "index_ingredients_on_name", unique: true
      t.index [ "recipes_active_count" ], name: "index_ingredients_on_recipes_active_count"
      t.index [ "slug" ], name: "index_ingredients_on_slug", unique: true
    end

    create_table "meals" do |t|
      t.integer "recipe_id"
      t.string "quantity"
      t.integer "ingredient_id"
      t.integer "unit_id"
      t.datetime "deleted_at"
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false
      t.index [ "deleted_at" ], name: "index_meals_on_deleted_at"
      t.index [ "ingredient_id" ], name: "index_meals_on_ingredient_id"
      t.index [ "recipe_id", "ingredient_id" ], name: "index_meals_on_recipe_and_ingredience", unique: true
      t.index [ "recipe_id" ], name: "index_meals_on_recipe_id"
      t.index [ "unit_id" ], name: "index_meals_on_unit_id"
    end

    create_table "recipes" do |t|
      t.string "name", collation: "NOCASE"
      t.integer "category_id"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.integer "kj"
      t.integer "fe"
      t.integer "kcal"
      t.integer "time_prep"
      t.integer "time_work"
      t.boolean "freezeable"
      t.bigint "user_id", null: false
      t.string "slug"
      t.datetime "deleted_at"
      t.integer "views_count", default: 0, null: false
      t.integer "ingredients_active_count", default: 0, null: false
      t.integer "ingredients_count", default: 0, null: false
      t.index [ "category_id" ], name: "fk_rails_22f4e84158"
      t.index [ "created_at" ], name: "index_recipes_on_created_at"
      t.index [ "deleted_at" ], name: "index_recipes_on_deleted_at"
      t.index [ "ingredients_active_count" ], name: "index_recipes_on_ingredients_active_count"
      t.index [ "ingredients_count" ], name: "index_recipes_on_ingredients_count"
      t.index [ "slug" ], name: "index_recipes_on_slug", unique: true
      t.index [ "user_id" ], name: "index_recipes_on_user_id"
    end

    create_table "site_settings" do |t|
      t.boolean "allow_signups", default: true, null: false
      t.datetime "created_at", null: false
      t.datetime "updated_at", null: false
    end

    create_table "units" do |t|
      t.string "name", collation: "NOCASE"
      t.text "description"
      t.boolean "glasses"
      t.boolean "drinks"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.string "slug"
      t.datetime "deleted_at"
      t.integer "position", default: 0, null: false
      t.integer "system", default: 0, null: false
      t.bigint "created_by_id"
      t.virtual "name_ci", type: :string, as: "lower(`name`)", stored: true
      t.index [ "created_by_id" ], name: "index_units_on_created_by_id"
      t.index [ "deleted_at" ], name: "index_units_on_deleted_at"
      t.index [ "name_ci" ], name: "index_units_on_name_ci", unique: true
      t.index [ "position" ], name: "index_units_on_position"
      t.index [ "slug" ], name: "index_units_on_slug", unique: true
      t.index [ "system" ], name: "index_units_on_system"
    end

    create_table "users" do |t|
      t.string "login"
      t.string "email", collation: "NOCASE"
      t.string "name"
      t.datetime "created_at", precision: nil
      t.datetime "updated_at", precision: nil
      t.string "encrypted_password", default: "", null: false
      t.string "reset_password_token"
      t.datetime "reset_password_sent_at", precision: nil
      t.datetime "remember_created_at", precision: nil
      t.integer "sign_in_count", default: 0, null: false
      t.datetime "current_sign_in_at", precision: nil
      t.datetime "last_sign_in_at", precision: nil
      t.string "current_sign_in_ip"
      t.string "last_sign_in_ip"
      t.string "confirmation_token"
      t.datetime "confirmed_at", precision: nil
      t.datetime "confirmation_sent_at", precision: nil
      t.string "unconfirmed_email"
      t.integer "failed_attempts", default: 0, null: false
      t.string "unlock_token"
      t.datetime "locked_at", precision: nil
      t.integer "role", default: 0, null: false
      t.integer "recipes_active_count", default: 0, null: false
      t.integer "recipes_count", default: 0, null: false
      t.string "locale"
      t.index [ "confirmation_token" ], name: "index_users_on_confirmation_token", unique: true
      t.index [ "email" ], name: "index_users_on_email", unique: true
      t.index [ "recipes_active_count" ], name: "index_users_on_recipes_active_count"
      t.index [ "reset_password_token" ], name: "index_users_on_reset_password_token", unique: true
      t.index [ "role" ], name: "index_users_on_role"
      t.index [ "unlock_token" ], name: "index_users_on_unlock_token", unique: true
    end

    add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
    add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"

    # The full-text index of the recipes.
    create_virtual_table "recipe_search_index", "fts5", [ "name", "description", "ingredients", "tokenize='trigram'" ]
  end

  # Going back would remove every table and all the data.
  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
