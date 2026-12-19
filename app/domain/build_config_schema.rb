# frozen_string_literal: true

require 'dry-schema'

ORBIT_TYPES = %w[hzco inner outer habitable warm cold].freeze
BODY_ORBIT_TYPES = %w[inner warm hzco cold outer habitable].freeze

UWP_CODE = /\A[0-9A-Z][0-9A-H]{6}-[0-9A-H]\z/i
UWP_LABELS = [
  'terrestrial',
  'small gas giant',
  'medium gas giant',
  'gas giant',
  'planetoid belt',
  'large gas giant',
  'super earth',
  'empty'
].freeze
MOON_UWP_LABELS = ['small moon', 'random'].freeze

CONFIG_NUMBER = [:integer, :float].freeze
EFFICIENCIES = [*-5..-1, *1..5].freeze
TARIFF_RATELESS_REGIMES = %w[free_trade varying].freeze
TARIFF_REGIMES = [
  *TARIFF_RATELESS_REGIMES, *%w[foreign_polity class_goods low moderate high extreme prohibitive]
].freeze

# JSON rather than Params: the YAML is sent to the generator as it was written, so a quoted
# number has to be an error here instead of being coerced.
TariffsSchema = Dry::Schema.JSON do
  required(:regime).filled(:string, included_in?: TARIFF_REGIMES)
  optional(:rate).filled(CONFIG_NUMBER, gteq?: 0)
end

EconomicsSchema = Dry::Schema.JSON do
  optional(:importance).filled(:integer)
  optional(:resourceFactor).filled(:integer, gteq?: 0)
  optional(:labourFactor).filled(:integer, gteq?: 0)
  optional(:infrastructure).filled(:integer, gteq?: 0)
  optional(:efficiency).filled(:integer, included_in?: EFFICIENCIES)
  optional(:resourceUnits).filled(:integer)
  optional(:perCapitaGWP).filled(CONFIG_NUMBER, gteq?: 0)
  optional(:totalGWP).filled(CONFIG_NUMBER, gteq?: 0)
  optional(:worldTradeNumber).filled(:integer, gteq?: 0)
  optional(:inequalityRating).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:developmentScore).filled(CONFIG_NUMBER, gteq?: 0)
  optional(:tariffs).hash(TariffsSchema)
end

CultureSchema = Dry::Schema.JSON do
  HasUwp::CULTURE_TRAIT_DATA.each do |trait|
    optional(trait[:key].to_sym).filled(:integer, gteq?: trait[:min], lteq?: trait[:max])
  end
end

MainWorldSchema = Dry::Schema.Params do
  required(:uwp).value(:string, format?: UWP_CODE)
  optional(:orbit).filled(:string, included_in?: BODY_ORBIT_TYPES)
  optional(:name).filled(:string)
  optional(:populationDigit).filled(:integer, gteq?: 0, lteq?: 9)
  optional(:economics).hash(EconomicsSchema)
  optional(:culture).hash(CultureSchema)
  optional(:eccentricity).filled(:float, gteq?: 0, lteq?: 1)
end

CoordinateSchema = Dry::Schema.Params do
  required(:x).filled(:integer, gteq?: 1, lteq?: 8)
  required(:y).filled(:integer, gteq?: 1, lteq?: 10)
end

CountsSchema = Dry::Schema.Params do
  optional(:density).filled(:integer, gteq?: 0, lteq?: 30)
  optional(:terrestrialPlanets).filled(:integer, gteq?: 0, lteq?: 20)
  optional(:planetoidBelts).filled(:integer, gteq?: 0, lteq?: 20)
  optional(:gasGiants).filled(:integer, gteq?: 0, lteq?: 20)
  optional(:mainWorld).filled(:hash) do
    required(:uwp).value(:string) { included_in?(UWP_LABELS) | format?(UWP_CODE) }
    optional(:orbit).maybe do
      (int? & gteq?(1)) | (str? & included_in?(ORBIT_TYPES))
    end
    optional(:name).filled(:string)
    optional(:language).filled(:string)
    optional(:moon).filled(:bool)
    optional(:populationDigit).filled(:integer, gteq?: 0, lteq?: 9)
    optional(:economics).hash(EconomicsSchema)
    optional(:culture).hash(CultureSchema)
    optional(:eccentricity).filled(:float, gteq?: 0, lteq?: 1)
  end
end

BaseStarSchema = Dry::Schema.Params do
  CLASS_TYPES = %w[Ia Ib II III IV V VI giant].freeze
  SPECIAL_TYPES = Star::SPECIAL_SPECTRAL_TYPES.keys.join('|')
  SPECTRAL_TYPES = /\A(?:[OBAFGKMLTY][0-9]|#{SPECIAL_TYPES})\z/

  required(:type).filled(:string, format?: SPECTRAL_TYPES)

  optional(:class).filled(:string, included_in?: CLASS_TYPES)

  optional(:name).filled(:string)

  optional(:mainWorld).hash(MainWorldSchema)

  optional(:bodies).array(:hash) do
    required(:uwp).value(:string) { included_in?(UWP_LABELS) | format?(UWP_CODE) }
    optional(:orbit).filled(:string, included_in?: BODY_ORBIT_TYPES)
    optional(:name).filled(:string)
    optional(:language).filled(:string)
    optional(:mainWorld).filled(:bool)
    optional(:populationDigit).filled(:integer, gteq?: 0, lteq?: 9)
    optional(:economics).hash(EconomicsSchema)
    optional(:culture).hash(CultureSchema)
    optional(:eccentricity).filled(:float, gteq?: 0, lteq?: 1)
    optional(:moonCount).filled(:integer, gteq?: 0, lteq?: 20)
    optional(:ringCount).filled(:integer, gteq?: 0, lteq?: 5)
    optional(:moons).array(:hash) do
      required(:uwp).value(:string) { included_in?(MOON_UWP_LABELS) | format?(UWP_CODE) }
      optional(:economics).hash(EconomicsSchema)
      optional(:culture).hash(CultureSchema)
    end
  end
end

NestedStarSchema = BaseStarSchema.merge(
  Dry::Schema.Params do
    optional(:companion).hash(BaseStarSchema)
    optional(:close).hash(BaseStarSchema)
    optional(:near).hash(BaseStarSchema)
    optional(:far).hash(BaseStarSchema)
  end
)

StarSchema = BaseStarSchema.merge(
  Dry::Schema.Params do
    optional(:companion).hash(NestedStarSchema)
    optional(:close).hash(NestedStarSchema)
    optional(:near).hash(NestedStarSchema)
    optional(:far).hash(NestedStarSchema)
  end
)

RogueSchema = Dry::Schema.Params do
  required(:type).filled(:string, included_in?: RogueObjectBuilder::TYPES)
  optional(:name).filled(:string)
  optional(:known).filled(:bool)
end

SubsectorRogueSchema = CoordinateSchema.merge(RogueSchema)

PopulatedRegionSchema = Dry::Schema.Params do
  optional(:allegiance).maybe(:string)
  optional(:minTechLevel).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:maxTechLevel).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:minLawLevel).filled(:integer, gteq?: 0, lteq?: 18)
  optional(:maxLawLevel).filled(:integer, gteq?: 0, lteq?: 18)
  optional(:minPopulationCode).filled(:integer, gteq?: 0, lteq?: 16)
  optional(:maxPopulationCode).filled(:integer, gteq?: 0, lteq?: 16)
  optional(:populationDM).filled(:integer, gteq?: -12, lteq?: 12)
  optional(:governmentTypes).array(:string).each(:filled?)
end

PopulatedSchema = Dry::Schema.Params do
  POPULATED_TYPES = %w[full hard-horizontal hard-vertical split-horizontal split-vertical].freeze

  required(:type).filled(:string, included_in?: POPULATED_TYPES)
  optional(:allegiance).maybe(:string)
  optional(:demarcation).filled(:integer, gteq?: 1, lteq?: 10)
  optional(:before).hash(PopulatedRegionSchema)
  optional(:after).hash(PopulatedRegionSchema)
  optional(:minTechLevel).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:maxTechLevel).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:minLawLevel).filled(:integer, gteq?: 0, lteq?: 18)
  optional(:maxLawLevel).filled(:integer, gteq?: 0, lteq?: 18)
  optional(:minPopulationCode).filled(:integer, gteq?: 0, lteq?: 16)
  optional(:maxPopulationCode).filled(:integer, gteq?: 0, lteq?: 16)
  optional(:populationDM).filled(:integer, gteq?: -12, lteq?: 12)
  optional(:governmentTypes).array(:string).each(:filled?)
end

SystemSchema = Dry::Schema.Params do
  required(:x).filled(:integer, gteq?: 1, lteq?: 8)
  required(:y).filled(:integer, gteq?: 1, lteq?: 10)
  optional(:name).filled(:string)
  optional(:language).filled(:string)
  optional(:primary).hash(StarSchema)
  optional(:surveyIndex).filled(:integer, gteq?: 0, lteq?: 12)
  optional(:bases).array(:string).each(:filled?)
  optional(:nobility).array(:string).each(included_in?: Tag::NOBILITY.keys)
  optional(:known).filled(:bool)
  optional(:allegiance).filled(:string)
  optional(:travelZone).maybe(:string)
  optional(:counts).hash(CountsSchema)
  optional(:mainWorld).hash(MainWorldSchema)
  optional(:rogues).value(:array).each { hash(RogueSchema) }
  optional(:limitedMainWorldEccentricity).filled(:bool)
  optional(:stellarTidalLocking).filled(:string, included_in?: StellarTidalLocking::VALUES)
end

SOPHONT_CHECK_VALUES = %w[standard rareEarth veryRareEarth none].freeze

SingleSystemSchema = Dry::Schema.Params do
  optional(:name).filled(:string)
  optional(:language).filled(:string)
  optional(:populated).hash(PopulatedSchema)
  optional(:primary).hash(StarSchema)
  optional(:surveyIndex).filled(:integer, gteq?: 0, lteq?: 12)
  optional(:bases).array(:string).each(:filled?)
  optional(:known).filled(:bool)
  optional(:allegiance).filled(:string)
  optional(:counts).hash(CountsSchema)
  optional(:mainWorld).hash(MainWorldSchema)
  optional(:sophontCheck).filled(:string, included_in?: SOPHONT_CHECK_VALUES)
  optional(:maxTechLevel).filled(:integer, gteq?: 0, lteq?: 33)
  optional(:nativeTechLevel).filled(:bool)
  optional(:rogues).value(:array).each { hash(RogueSchema) }
  optional(:limitedMainWorldEccentricity).filled(:bool)
  optional(:stellarTidalLocking).filled(:string, included_in?: StellarTidalLocking::VALUES)
end

BuildConfigSchema = Dry::Schema.Params do
  config.validate_keys = true

  VALID_TYPES = %w[DENSE STANDARD MODERATE LOW SPARSE MINIMAL RIFT RIFT_FADE DEEP_RIFT EMPTY].freeze

  optional(:unusualChance).filled(:integer, gteq?: 0, lteq?: 100)
  optional(:defaultSI).filled(:integer, gteq?: 0, lteq?: 12)
  required(:type).filled(:string, included_in?: VALID_TYPES)
  optional(:language).filled(:string)

  optional(:exclude).value(:array).each { hash(CoordinateSchema) }
  optional(:required).value(:array).each { hash(SystemSchema) }
  optional(:systems).value(:array).each { hash(SystemSchema) }
  optional(:rogues).value(:array).each { hash(SubsectorRogueSchema) }

  optional(:populated).hash(PopulatedSchema)
  optional(:sophontCheck).filled(:string, included_in?: SOPHONT_CHECK_VALUES)
  optional(:maxTechLevel).filled(:integer, gteq?: 0, lteq?: 33)
  optional(:nativeTechLevel).filled(:bool)
  optional(:allowCaptiveGovernment).filled(:bool)
  optional(:limitedMainWorldEccentricity).filled(:bool)
  optional(:stellarTidalLocking).filled(:string, included_in?: StellarTidalLocking::VALUES)
end
