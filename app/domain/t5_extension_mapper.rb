# frozen_string_literal: true

# Converts the T5 Importance {Ix}, Economic (Ex) and Cultural [Cx] extensions of a
# Second Survey row into the World Builder's Handbook values a build configuration takes.
# The handbook (pg. 184 and 186-188) gives the conversion from its own values to T5; this
# is the reverse. An extension that is missing or cannot be read is left out, so the
# generator rolls it.
class T5ExtensionMapper
  EHEX = "[#{HexDigit::HEX_DIGITS}]".freeze
  IMPORTANCE_FORMAT = /\A\{\s*(?<importance>[+-]?\d+)\s*\}\z/
  ECONOMIC_FORMAT = /\A\(\s*(?<resources>#{EHEX})(?<labour>#{EHEX})(?<infrastructure>#{EHEX})\s*(?<efficiency>[+-]\d+)\s*\)\z/
  CULTURAL_FORMAT = /\A\[\s*(?<heterogeneity>#{EHEX})(?<acceptance>#{EHEX})(?<strangeness>#{EHEX})(?<symbols>#{EHEX})\s*\]\z/

  UNPOPULATED = '0'
  UWP_POPULATION_INDEX = 4

  # "a factor of 0 is always treated as +1 instead" (pg. 188)
  EFFICIENCY_FOR_ZERO = 1
  EFFICIENCY_RANGE = (-5..5)

  # Strangeness is two thirds of Uniqueness, rounded up, so two Uniqueness values can give
  # the same Strangeness. This takes the higher.
  UNIQUENESS_PER_STRANGENESS = Rational(3, 2)

  def initialize(row)
    @row = row
  end

  def economics
    return if unpopulated?

    { **importance, **economic_factors }.presence
  end

  def culture
    return if unpopulated?

    match = CULTURAL_FORMAT.match(@row['[Cx]'].to_s.strip)
    return unless match

    within_trait_limits(
      'diversity' => ehex(match[:heterogeneity]),
      'xenophilia' => ehex(match[:acceptance]),
      'uniqueness' => (ehex(match[:strangeness]) * UNIQUENESS_PER_STRANGENESS).floor,
      'symbology' => ehex(match[:symbols])
    )
  end

  private

  def unpopulated?
    @row['UWP'].to_s[UWP_POPULATION_INDEX] == UNPOPULATED
  end

  def importance
    match = IMPORTANCE_FORMAT.match(@row['{Ix}'].to_s.strip)
    match ? { 'importance' => match[:importance].to_i } : {}
  end

  def economic_factors
    match = ECONOMIC_FORMAT.match(@row['(Ex)'].to_s.strip)
    return {} unless match

    {
      'resourceFactor' => ehex(match[:resources]),
      'labourFactor' => ehex(match[:labour]),
      'infrastructure' => ehex(match[:infrastructure]),
      'efficiency' => efficiency(match[:efficiency].to_i)
    }
  end

  def efficiency(value)
    return EFFICIENCY_FOR_ZERO if value.zero?

    value.clamp(EFFICIENCY_RANGE)
  end

  def within_trait_limits(traits)
    HasUwp::CULTURE_TRAIT_DATA.each_with_object({}) do |trait, limited|
      value = traits[trait[:key]]
      limited[trait[:key]] = value.clamp(trait[:min], trait[:max]) if value
    end
  end

  def ehex(digit)
    HexDigit::HEX_DIGITS.index(digit)
  end
end
