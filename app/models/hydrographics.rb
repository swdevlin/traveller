class Hydrographics
  include ActiveModel::Model
  include ActiveModel::Attributes

  # Surface distribution, WBH p. 100, indexed by the 2D-2 roll. Ranges use ASCII hyphens, as the generator does.
  DISTRIBUTIONS = {
    0 => { description: 'Extremely Dispersed', effect: 'Many minor and small bodies: no major bodies' },
    1 => { description: 'Very Dispersed', effect: 'Mostly minor bodies: 5-10% of the surface coverage is in major bodies' },
    2 => { description: 'Dispersed', effect: 'Mostly minor bodies: 10-20% of the surface coverage is in major bodies' },
    3 => { description: 'Scattered', effect: 'Roughly 20-30% or less of the surface coverage is in major bodies' },
    4 => { description: 'Slightly Scattered', effect: 'Roughly 30-40% or less of the surface coverage is in major bodies' },
    5 => { description: 'Mixed', effect: 'Mix of major and minor bodies: roughly 40-60% of body coverage is major' },
    6 => { description: 'Slightly Skewed', effect: 'Roughly 60-70% of surface coverage is in major bodies' },
    7 => { description: 'Skewed', effect: 'Roughly 70-80% of surface coverage is in major bodies' },
    8 => { description: 'Concentrated', effect: 'Mostly major bodies: 80-90% of the surface coverage is in major bodies' },
    9 => { description: 'Very Concentrated', effect: 'Single very large major body: 90-95% of body coverage is in one body' },
    10 => { description: 'Extremely Concentrated',
            effect: 'Single very large major body: 95% or more of body coverage is in one body' }
  }.freeze

  GEOGRAPHIES = %w[ocean land].freeze

  attribute :code, :integer
  attribute :liquid, :string
  attribute :percentage, :float
  attribute :distribution_roll, :integer
  attribute :distribution_description, :string
  attribute :distribution_effect, :string
  attribute :geography, :string
  attribute :previous_liquid, :string

  # Reads the generator layout: `distribution` is `{ roll, description, effect }` or null. Rows stored before
  # `bin/rails hydrographics:backfill` hold the bare roll as an integer, which takes its text from DISTRIBUTIONS.
  def self.from_hash(hash)
    return nil if hash.blank?

    distribution = hash['distribution']
    distribution = { 'roll' => distribution.to_i } if distribution.is_a?(Numeric)
    distribution = {} unless distribution.is_a?(Hash)
    hydrographics = new(code: hash['code'], liquid: hash['liquid'], percentage: hash['percentage'],
                        geography: hash['geography'], previous_liquid: hash['previousLiquid'])
    hydrographics.distribution_roll = distribution['roll']
    # Keep the generator's own text where it sent some, rather than the table's.
    hydrographics.distribution_description = distribution['description'] if distribution['description'].present?
    hydrographics.distribution_effect = distribution['effect'] if distribution['effect'].present?
    hydrographics
  end

  # Setting the roll by hand refills the description and effect from the WBH table.
  def distribution_roll=(value)
    super
    entry = DISTRIBUTIONS[distribution_roll]
    self.distribution_description = entry&.dig(:description)
    self.distribution_effect = entry&.dig(:effect)
  end

  # A world with no surface liquid has no distribution or geography.
  def wet? = code.to_i.positive?

  def distribution
    return nil unless wet? && !distribution_roll.nil?

    { 'roll' => distribution_roll, 'description' => distribution_description, 'effect' => distribution_effect }
  end

  # "Molten Sodium (was Water)" when the original liquid boiled off and was replaced.
  def liquid_label
    return liquid if previous_liquid.blank?

    "#{liquid} (was #{previous_liquid})"
  end

  def to_h
    {
      'code' => code,
      'percentage' => percentage,
      'distribution' => distribution,
      'geography' => wet? ? geography.presence : nil,
      'liquid' => liquid,
      'previousLiquid' => previous_liquid.presence
    }
  end
end
