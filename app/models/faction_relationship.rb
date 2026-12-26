# frozen_string_literal: true

# How two factions of a balkanised world regard each other (WBH 161). A pair has one row, with the lower id first.
class FactionRelationship < ApplicationRecord
  belongs_to :faction_a, class_name: 'Faction', touch: true
  belongs_to :faction_b, class_name: 'Faction'

  LEVELS = {
    0 => ['Alliance', 'Factions present a united front against any opposition'],
    1 => ['Cooperation', 'Factions support the actions of one another'],
    2 => ['Truce', 'Factions do not oppose each other’s actions'],
    3 => ['Competition', 'Factions compete within the bounds of the legal system'],
    4 => ['Resistance', 'Factions engage in disobedience and peaceful protests'],
    5 => ['Riots', 'Factions engage in violent protest or riot actions'],
    6 => ['Uprising', 'Factions engage in periodic murder, sabotage, bombings and raids'],
    7 => ['Insurgency', 'Regions under factional control, widespread guerrilla warfare'],
    8 => ['War', 'Ongoing conventional warfare between factions'],
    9 => ['Total War', 'Warfare with the aim of conquest or annihilation']
  }.freeze

  validates :code, inclusion: { in: LEVELS.keys }
  validates :faction_b_id, uniqueness: { scope: :faction_a_id }
  validate :factions_share_a_world

  before_validation :put_lower_id_first

  def label = LEVELS.dig(code, 0)
  def description = LEVELS.dig(code, 1)

  # WBH 161, such as I+II=6
  def profile = "#{faction_a.designation}+#{faction_b.designation}=#{code}"

  private

  def put_lower_id_first
    return unless faction_a && faction_b && faction_a.id > faction_b.id

    self.faction_a, self.faction_b = faction_b, faction_a
  end

  def factions_share_a_world
    return if faction_a.nil? || faction_b.nil?
    return if faction_a_id != faction_b_id && faction_a.stellar_object_id == faction_b.stellar_object_id

    errors.add(:faction_b_id, 'must be another faction of the same world')
  end
end
