# frozen_string_literal: true

# The factions of a balkanised world (Government 7) and, as rows with a parent, the nations in each. Systems are
# cleared and re-imported with delete_all, so the database does the cascading.
class CreateFactions < ActiveRecord::Migration[8.1]
  def change
    create_table :factions do |t|
      t.references :stellar_object, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :parent, foreign_key: { to_table: :factions, on_delete: :cascade }
      t.string :name
      t.string :language
      t.integer :position, null: false
      t.string :strength
      t.bigint :population, null: false, default: 0
      t.boolean :starport_host, null: false, default: false
      t.jsonb :data, null: false, default: {}
      t.text :player_notes
      t.text :referee_notes

      t.timestamps
    end

    add_index :factions, %i[stellar_object_id parent_id position]
    add_index :factions, :stellar_object_id, unique: true, where: 'starport_host', name: 'index_factions_on_starport_host'

    create_table :faction_relationships do |t|
      t.references :faction_a, null: false, foreign_key: { to_table: :factions, on_delete: :cascade }, index: false
      t.references :faction_b, null: false, foreign_key: { to_table: :factions, on_delete: :cascade }
      t.integer :code, null: false
      t.text :notes

      t.timestamps
    end

    add_index :faction_relationships, %i[faction_a_id faction_b_id], unique: true

    add_reference :cities, :faction, foreign_key: { on_delete: :nullify }
  end
end
