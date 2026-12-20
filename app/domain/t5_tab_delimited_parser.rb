# frozen_string_literal: true

class T5TabDelimitedParser
  MAX_REPORTED_ERRORS = 5

  class InvalidFile < StandardError
    def initialize(errors)
      errors = Array(errors)
      message = errors.first(MAX_REPORTED_ERRORS).join('; ')
      extra = errors.size - MAX_REPORTED_ERRORS
      message += "; and #{extra} more" if extra.positive?
      super("The T5 file could not be read. #{message}")
    end
  end

  def self.parse(text)
    new(parse_rows(text))
  end

  def self.parse_rows(text)
    lines = text.to_s.lines.map(&:chomp)
    return [] if lines.empty?

    headers = lines.first.split("\t")
    raise InvalidFile, 'Missing Hex column in header row' unless headers.include?('Hex')

    errors = []
    rows = []
    lines.each_with_index.drop(1).each do |line, index|
      next if line.strip.empty?

      values = line.split("\t")
      row = headers.each_with_index.with_object({}) { |(header, i), hash| hash[header] = values[i] }
      if valid_hex?(row['Hex'])
        rows << row
      else
        errors << "Line #{index + 1}: missing or invalid Hex (#{row['Hex'].inspect})"
      end
    end
    raise InvalidFile, errors if errors.any?

    rows
  end

  def self.valid_hex?(hex)
    return false unless hex.to_s.match?(/\A\d{4}\z/)

    hex[0, 2].to_i.between?(1, 32) && hex[2, 2].to_i.between?(1, 40)
  end
  private_class_method :valid_hex?
  private_class_method :parse_rows

  def initialize(systems)
    @systems = systems
  end

  attr_reader :systems

  def ensure_allegiances
    systems.each do |sys|
      code = sys['Allegiance'].presence
      next unless code

      Allegiance.find_or_create_by!(code: code) do |a|
        a.name = code
      end
    end
  end

  def ensure_travel_zones
    systems.each do |sys|
      code = sys['Zone'].presence
      next unless code

      TravelZone.find_or_create_by!(code: code) do |tz|
        tz.name   = code
        tz.colour = '#6b7280'
      end
    end
  end

  def build_plan(survey_index: nil)
    plan = { 'type' => 'STANDARD' }
    plan['surveyIndex'] = survey_index if survey_index
    plan['systems'] = systems.map { |sys| build_system_definition(sys) }
    plan.to_yaml
  end

  def build_plans_by_subsector(survey_index: nil)
    ensure_allegiances
    ensure_travel_zones
    systems.group_by { |sys| subsector_letter_for_hex(sys['Hex']) }
           .compact
           .transform_values { |subset| self.class.new(subset).build_plan(survey_index: survey_index) }
  end

  def subsector_letter_for_hex(hex)
    return nil if hex.blank?

    col = hex[0, 2].to_i
    row = hex[2, 2].to_i
    return nil if col < 1 || col > 32 || row < 1 || row > 40

    ('A'..'P').to_a[((row - 1) / 10) * 4 + ((col - 1) / 8)]
  end

  private

  def build_system_definition(sys)
    hex = sys['Hex']
    x = ((hex[0, 2].to_i - 1) % 8) + 1
    y = ((hex[2, 2].to_i - 1) % 10) + 1

    entry = { 'x' => x, 'y' => y }
    entry['name'] = sys['Name'] if sys['Name'].present?

    pbg = sys['PBG']
    if pbg.blank? || pbg == '???'
      entry['surveyIndex'] = 3
    else
      entry['surveyIndex'] = 12
      belts = pbg[1].to_i
      gas_giants = pbg[2].to_i
      extensions = T5ExtensionMapper.new(sys)
      entry['counts'] = {
        'mainWorld' => {
          'uwp' => sys['UWP'],
          'orbit' => 'hzco',
          'name' => sys['Name'],
          'populationDigit' => pbg[0].to_i,
          'economics' => extensions.economics,
          'culture' => extensions.culture
        }.compact,
        'terrestrialPlanets' => terrestrial_planet_count(sys['W'], pbg, belts, gas_giants),
        'planetoidBelts' => belts,
        'gasGiants' => gas_giants
      }
      stars = parse_stars(sys['Stars'])
      entry['primary'] = stars.first
      case stars.length
      when 2
        entry['primary']['near'] = stars[1]
      when 3
        entry['primary']['near'] = stars[1]
        entry['primary']['far'] = stars[2]
      when 4..9
        entry['primary']['close'] = stars[1]
        entry['primary']['near'] = stars[2]
        entry['primary']['far'] = stars[3]
      end
    end

    entry['bases'] = sys['Bases'].present? ? sys['Bases'].chars : []
    entry['allegiance'] = sys['Allegiance'].presence
    entry['travelZone'] = sys['Zone'].presence
    nobility = sys['Nobility'].to_s.chars.select { Tag::NOBILITY.key?(it) }.uniq
    entry['nobility'] = nobility if nobility.any?

    entry.compact
  end

  def terrestrial_planet_count(worlds, pbg, belts, gas_giants)
    return pbg[0].to_i if worlds.blank?

    (worlds.to_i - gas_giants - belts - 1).clamp(0, 20)
  end

  def parse_stars(stars)
    tokens = stars.to_s.split
    parsed = []
    while (type = tokens.shift)
      next parsed << { 'type' => type } if classless_star?(type)

      klass = tokens.shift
      parsed << { 'type' => type, 'class' => klass } if klass
    end
    parsed
  end

  # Remnants and brown dwarfs are listed without a luminosity class, as in 'F7 V BD M3 V'.
  def classless_star?(type)
    Star::SPECIAL_SPECTRAL_TYPES.key?(type) || Star::BROWN_DWARF_TYPES.include?(type[0])
  end
end
