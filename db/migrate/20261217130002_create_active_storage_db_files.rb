# File bytes for the "database" Active Storage service: photos survive restarts on
# Render's free plan (no persistent disk). Switch to Cloudflare R2 later with
# ACTIVE_STORAGE_SERVICE=r2 — no code change.
class CreateActiveStorageDbFiles < ActiveRecord::Migration[8.0]
  def change
    create_table :active_storage_db_files do |t|
      t.string :key, null: false
      t.binary :data, null: false
      t.datetime :created_at, null: false
      t.index :key, unique: true
    end
  end
end
