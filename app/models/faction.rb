# frozen_string_literal: true

# A faction of a balkanised world (WBH 156), or a nation within one, which is a row with a parent.
#
# The nations of a faction share its government, law and culture, and are read from it. One nation hosts the starport,
# and the world's law and tech levels are that nation's: they are read from the world and not kept here, so that editing
# the world cannot leave the two disagreeing.
class Faction < ApplicationRecord
  include HasUwp::GovernanceAccessors
  include HasUwp::LegalSystemAccessors
  include HasUwp::TechLevelAccessors
  include HasSocialFields

  # Not touched: that would reach the system and the sector, whose maps show no factions. What does show them, the star
  # system detail JSON, is versioned on them directly (StarSystemDetailVersion).
  belongs_to :stellar_object
  belongs_to :parent, class_name: 'Faction', optional: true, inverse_of: :nations
  has_many :nations, class_name: 'Faction', foreign_key: :parent_id, inverse_of: :parent, dependent: :delete_all
  has_many :cities

  OFFICIAL_GOVERNMENT = 'G'

  # WBH 160, Faction Strength
  STRENGTHS = {
    'O' => 'Obscure group',
    'F' => 'Fringe group',
    'M' => 'Minor group',
    'N' => 'Notable group',
    'S' => 'Significant',
    'P' => 'Overwhelming popular support',
    OFFICIAL_GOVERNMENT => 'Official government'
  }.freeze

  GOVERNMENT_FIELDS = %i[government_code government_authority government_centralisation government_judicial
                         government_executive government_legislative].freeze
  LAW_FIELDS = %i[law_level_code law_level_weapons_and_armour law_level_criminal_law law_level_economic_law
                  law_level_private_law law_level_personal_rights law_level_uniformity law_level_judicial_system
                  law_level_death_penalty law_level_presumed_innocence
                  law_level_econometric_infractions_administrative].freeze
  TECH_FIELDS = %i[tech_level_code tech_level_energy tech_level_electronics tech_level_manufacturing tech_level_medical
                   tech_level_environmental tech_level_land tech_level_sea tech_level_air tech_level_space
                   tech_level_personal_military tech_level_heavy_military].freeze
  COMMON_FIELDS = %i[name language population low_common_tech_level player_notes referee_notes].freeze

  scope :blocs, -> { where(parent_id: nil) }
  scope :in_order, -> { order(:position, :id) }
  scope :largest_first, -> { order(population: :desc, position: :asc) }

  validates :population, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :language, inclusion: { in: -> { WordGenerator.languages.map(&:to_s) }, allow_blank: true }
  validates :strength, inclusion: { in: STRENGTHS.keys }, allow_blank: true
  validates :government_code, presence: true, unless: :nation?
  validates :law_level_code, :tech_level_code, :low_common_tech_level,
            numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :parent_is_a_faction_of_the_world

  before_validation :assign_position, on: :create

  def nation? = parent_id.present? || parent.present?

  # Such as II, or II.I for a nation (WBH 161)
  def designation
    numeral = RomanNumeral.convert(position)
    nation? ? "#{parent.designation}.#{numeral}" : numeral
  end

  def display_name = name.presence || "#{nation? ? 'Nation' : 'Faction'} #{designation}"

  # WBH 161, such as I-B-G
  def profile = [designation, government_code && HexDigit.hex_digit(government_code), strength].compact_blank.join('-')

  # The UWP population digit for this many people: the power of ten, or 1 for fewer than a hundred.
  def population_code
    population.to_i.positive? ? [population.digits.size - 1, 1].max : 0
  end

  # A nation's own, or those of every nation in a faction.
  def major_cities = nation? ? cities : City.where(faction_id: nations.select(:id))

  # Of the world's people, from 0 to 1.
  def population_share
    total = stellar_object.census_population.to_i
    total.positive? ? population.fdiv(total) : nil
  end

  def hosts_starport?
    return starport_host? if nation?

    nations.loaded? ? nations.any?(&:starport_host?) : nations.exists?(starport_host: true)
  end

  def government = nation? ? parent.government : super
  def culture = nation? ? parent.culture : data['culture']

  def law_level
    return parent.law_level if nation?

    hosts_starport? ? stellar_object.law_level : super
  end

  def tech_level = hosts_starport? ? stellar_object.tech_level : super

  # A faction always has a government, laws and technology, unlike a world nobody lives on.
  def no_government? = false
  def no_law_level? = false
  def no_tech_level? = false

  # The highest is the tech level itself (WBH 175).
  def low_common_tech_level = data['low_common_tech_level']

  def low_common_tech_level=(value)
    self.data = data.merge('low_common_tech_level' => value.presence&.to_i)
  end

  def culture_trait(trait) = culture&.dig(trait[:key])

  def per_capita_gwp = data.dig('economics', 'perCapitaGWP')
  def development_score = data.dig('economics', 'developmentScore')
  def total_gwp = data.dig('economics', 'totalGWP')
  def inequality_rating = (nation? ? parent : self).data.dig('economics', 'inequalityRating')

  def relationships
    FactionRelationship.where(faction_a_id: id).or(FactionRelationship.where(faction_b_id: id))
  end

  # What a form may change: a nation has its faction's government and law, and the starport's host has the world's law and
  # tech levels, which are edited on the world.
  def editable_fields
    fields = COMMON_FIELDS.dup
    fields.push(:strength, *GOVERNMENT_FIELDS) unless nation?
    fields.push(*LAW_FIELDS) unless nation? || hosts_starport?
    fields.push(*TECH_FIELDS) unless hosts_starport?
    fields
  end

  def effective_language(campaign)
    language.presence || stellar_object.effective_language(campaign)
  end

  # Moves the starport to this nation. The world takes the law of its faction. The tech level stays: whichever nation has
  # the starport has the highest on the world (WBH 175). What the old host was reading from the world it now keeps.
  def host_starport!
    raise ArgumentError, 'only a nation can host the starport' unless nation?

    transaction do
      world = stellar_object
      world.lock!
      previous = world.starport_nation
      next if previous == self

      incoming_law = parent.law_level
      previous&.keep_world_values!(world, law: previous.parent_id != parent_id)
      update!(starport_host: true)
      world.law_level = incoming_law if incoming_law
      world.save!
    end
  end

  protected

  def keep_world_values!(world, law:)
    update!(starport_host: false, tech_level: world.tech_level&.to_h)
    return unless law

    parent.nations.reset
    parent.update!(law_level: world.law_level&.to_h, tech_level: world.tech_level&.to_h)
  end

  private

  def assign_position
    siblings = Faction.where(stellar_object_id: stellar_object_id, parent_id: parent_id)
    self.position ||= siblings.maximum(:position).to_i + 1
  end

  def parent_is_a_faction_of_the_world
    return if parent.nil? || (!parent.nation? && parent.stellar_object_id == stellar_object_id)

    errors.add(:parent_id, 'must be a faction of this world')
  end
end
