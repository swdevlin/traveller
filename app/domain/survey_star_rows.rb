# frozen_string_literal: true

# The rows of the Stars table on the IISS Class 0/I Survey form (form 0421B-0I), as strings ready to print.
#
# Each star has a row. A star with a companion is split into its two components (Aa and Ab) followed by a composite
# row for the pair (Aab (A)). Each star that is not the primary is then followed by a composite row for it and
# everything inside it (AB, ABC). A composite row sums the mass and luminosity of its members, has no class,
# temperature or diameter, and shows the orbit of its outermost member.
#
# Periods shorter than a year are given in days (`d`), longer ones in years (`y`).
#
# The MAO and HZCO columns are the star's own by default. A pair's habitable zone is worked out from both stars,
# so with `pair_zone_on_composite` (the Class II/III form's convention) they are shown on the pair's composite row
# instead, and the two components are left without.
class SurveyStarRows
  include SurveyFormatting

  Row = Struct.new(:component, :classification, :mass, :temperature, :diameter, :luminosity, :orbit, :au,
                   :eccentricity, :period, :mao, :hzco, keyword_init: true)

  LUMINOSITY_PRECISION = 4

  def initialize(star_system, pair_zone_on_composite: false)
    @stars = star_system.ordered_stars.to_a
    @pair_zone_on_composite = pair_zone_on_composite
  end

  # The number of stars, not counting composite rows.
  def star_count = @stars.size

  def rows
    @rows ||= build_rows
  end

  private

  def build_rows
    rows = []
    group_mass = 0.0
    group_luminosity = 0.0
    letters = ''

    leading_stars.each do |star|
      companion = star.companion
      letter = star.orbit_sequence.to_s[0] || ''
      members = [star, companion].compact

      if companion
        rows << star_row(star, "#{letter}a", zone: !@pair_zone_on_composite)
        rows << star_row(companion, companion.orbit_sequence.presence || "#{letter}b", zone: !@pair_zone_on_composite)
        rows << composite_row("#{letter}ab (#{letter})", members, orbit_of: companion,
                                                                 zone_of: (star if @pair_zone_on_composite))
      else
        rows << star_row(star, letter)
      end

      group_mass += members.sum { |member| member.mass.to_f }
      group_luminosity += members.sum { |member| member.luminosity.to_f }
      letters += letter
      next if star.orbiting_id.nil?

      rows << composite_row(letters, nil, orbit_of: star, mass: group_mass, luminosity: group_luminosity)
    end
    rows
  end

  # Every star except the companions, which are rows of the star they accompany.
  def leading_stars
    companion_ids = @stars.filter_map(&:companion_id)
    @stars.reject { |star| companion_ids.include?(star.id) }
  end

  def star_row(star, component, zone: true)
    Row.new(component: component, classification: star.spectral_classification,
            mass: decimal(star.mass, MASS_PRECISION), temperature: whole(star.temperature),
            diameter: decimal(star.diameter, MASS_PRECISION), luminosity: decimal(star.luminosity, LUMINOSITY_PRECISION),
            **zone_columns(zone ? star : nil), **orbit_columns(star))
  end

  def composite_row(component, members, orbit_of:, mass: nil, luminosity: nil, zone_of: nil)
    mass ||= members.sum { |member| member.mass.to_f }
    luminosity ||= members.sum { |member| member.luminosity.to_f }
    Row.new(component: component, classification: BLANK, mass: decimal(mass, MASS_PRECISION), temperature: BLANK,
            diameter: BLANK, luminosity: decimal(luminosity, LUMINOSITY_PRECISION), **zone_columns(zone_of),
            **orbit_columns(orbit_of))
  end

  def zone_columns(star)
    return { mao: BLANK, hzco: BLANK } if star.nil?

    { mao: decimal(star.minimum_allowable_orbit), hzco: decimal(star.hzco) }
  end

  def orbit_columns(star)
    return { orbit: '0', au: BLANK, eccentricity: BLANK, period: BLANK } if star.orbiting_id.nil?

    { orbit: decimal(star.orbit), au: decimal(star.au, 3), eccentricity: decimal(star.eccentricity),
      period: period(star.period) }
  end
end
