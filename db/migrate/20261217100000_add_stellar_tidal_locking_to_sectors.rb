# frozen_string_literal: true

# Nullable: a blank value means the sector uses the default for its source, so existing
# TravellerMap sectors pick up the restrictive default without rewriting their builds.
class AddStellarTidalLockingToSectors < ActiveRecord::Migration[8.1]
  def change
    add_column :sectors, :stellar_tidal_locking, :string
  end
end
