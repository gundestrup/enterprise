# Keys for programs that use the API. Only a fingerprint of each key is stored.
class CreateApiKeys < ActiveRecord::Migration[8.1]
  def change
    create_table :api_keys do |t|
      t.references :user, null: false
      t.string :name, null: false
      t.string :token_digest, null: false, index: { unique: true }
      t.string :token_hint, null: false
      t.date :expires_on
      t.datetime :last_used_at
      t.timestamps
    end
  end
end
