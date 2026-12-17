# frozen_string_literal: true

# The stellarTidalLocking generation directive: whether the generator may synchronously
# lock planets to their stars. Established Charted Space data predates the WBH tidal
# locking rules, so TravellerMap sectors restrict it by default.
module StellarTidalLocking
  UNRESTRICTED = 'unrestricted'
  EXCLUDE_MAIN_WORLD = 'excludeMainWorld'
  EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS = 'excludeMainWorldAndOuterWorlds'
  DISABLED = 'disabled'

  VALUES = [UNRESTRICTED, EXCLUDE_MAIN_WORLD, EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS, DISABLED].freeze

  LABELS = {
    UNRESTRICTED => 'Unrestricted',
    EXCLUDE_MAIN_WORLD => 'Exclude Main World',
    EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS => 'Exclude Main World and Outer Worlds',
    DISABLED => 'Disabled'
  }.freeze

  GENERATOR_DEFAULT = UNRESTRICTED
  YAML_KEY = 'stellarTidalLocking'

  def self.default_for_source(source)
    source == 'traveller_map' ? EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS : GENERATOR_DEFAULT
  end

  def self.label(value)
    LABELS.fetch(value, value.to_s)
  end

  def self.options
    VALUES.map { |value| [LABELS[value], value] }
  end
end
