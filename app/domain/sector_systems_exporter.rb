# frozen_string_literal: true

# A summary of every star system in a sector, in hex order, and the network links between them, as a hash ready to be written as JSON
# (see the `sectors:export_systems` rake task).
#
# The file is read by a browser holding many systems, so codes are strings rather than nested objects and lists, and
# every system has every key: both take less memory once parsed.
class SectorSystemsExporter
  UWP_FORMAT = /\A
    (?<starport>[0-9A-Z])(?<size>[0-9A-Z])(?<atmosphere>[0-9A-Z])(?<hydrographics>[0-9A-Z])
    (?<population>[0-9A-Z])(?<government>[0-9A-Z])(?<law_level>[0-9A-Z])-(?<tech_level>[0-9A-Z])
  \z/x

  def initialize(sector)
    @sector = sector
  end

  def call
    {
      sector: { name: @sector.name, x: @sector.x, y: @sector.y },
      systems: star_systems.map { |star_system| export_system(star_system) },
      network_links: network_links
    }
  end

  private

  def star_systems
    @sector.systems_scope
           .includes({ parsec: :sector }, :allegiance, :facilities, main_world: :trade_codes)
           .sort_by { |star_system| [star_system.parsec.hex_code, star_system.id] }
  end

  def export_system(star_system)
    bases = star_system.facilities.map(&:code).sort
    trade_codes = star_system.trade_codes.map(&:code).sort
    uwp = UWP_FORMAT.match(star_system.main_world_uwp.to_s)
    estimate = trade_estimate(uwp, trade_codes, bases)

    {
      address: star_system.parsec.hex_code,
      name: star_system.name,
      allegiance: star_system.allegiance&.code,
      uwp: uwp&.to_s,
      significance: star_system.main_world_importance || estimate&.importance,
      wtn: star_system.main_world_wtn || estimate&.world_trade_number,
      trade_codes: trade_codes.join(' '),
      bases: bases.join(' ')
    }
  end

  # Stands in for the figures a world is stored without: readers of the file need them for every world.
  # There is nothing to work from when a system has no main world, or its main world (a gas giant, say) has no full UWP.
  def trade_estimate(uwp, trade_codes, bases)
    return unless uwp

    WorldTradeEstimate.new(starport: uwp[:starport], population: uwp[:population], tech_level: uwp[:tech_level],
                           trade_codes: trade_codes, bases: bases)
  end

  # Pairs of addresses, grouped by the name of their route.
  def network_links
    @sector.network_links
           .includes(:jump_route, from_star_system: { parsec: :sector }, to_star_system: { parsec: :sector })
           .group_by { |link| link.jump_route.name }
           .sort.to_h
           .transform_values { |links| links.map { |link| link_ends(link) }.sort }
  end

  def link_ends(link) = [link_address(link.from_star_system), link_address(link.to_star_system)]

  # A link can cross the sector's border: an address in another sector has that sector's name in front.
  def link_address(star_system)
    parsec = star_system.parsec
    parsec.sector_id == @sector.id ? parsec.hex_code : "#{parsec.sector.name} #{parsec.hex_code}"
  end
end
