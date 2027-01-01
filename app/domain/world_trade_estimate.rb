# frozen_string_literal: true

# The importance and World Trade Number of a main world worked out from its UWP, trade codes and bases, for worlds
# stored without them (the generator gives no economics to an uninhabited world). Neither involves a dice roll.
# Mirrors `importance` and `worldTradeNumber` in the generator's EconomicsGenerator (WBH 186 and 190).
class WorldTradeEstimate
  IMPORTANT_TRADE_CODES = %w[Ag In Ri].freeze
  CORSAIR_BASE = 'C'
  WAYSTATION = 'W'

  # Columns are the base WTN in steps of two: 0-1, 2-3, 4-5 and so on up to 14+.
  WTN_STARPORT_MODIFIERS = {
    'A' => [3, 2, 2, 1, 1, 0, 0, 0],
    'B' => [2, 2, 1, 1, 0, 0, -1, -2],
    'C' => [2, 1, 1, 0, 0, -1, -2, -3],
    'D' => [1, 1, 0, 0, -1, -2, -3, -4],
    'E' => [1, 0, 0, -1, -2, -3, -4, -5],
    'X' => [0, 0, -5, -6, -7, -8, -9, -10]
  }.freeze

  def initialize(starport:, population:, tech_level:, trade_codes: [], bases: [])
    @starport = starport
    @population = HexDigit::HEX_DIGITS.index(population)
    @tech_level = HexDigit::HEX_DIGITS.index(tech_level)
    @trade_codes = trade_codes
    @bases = bases
  end

  def importance
    starport_importance + population_importance + tech_level_importance +
      (@trade_codes & IMPORTANT_TRADE_CODES).size + base_importance
  end

  def world_trade_number
    base = @population + tech_level_trade_modifier
    modifiers = WTN_STARPORT_MODIFIERS[@starport]
    base += modifiers[[[base, 0].max / 2, modifiers.size - 1].min] if modifiers
    [base, 0].max
  end

  private

  def starport_importance
    case @starport
    when 'A', 'B' then 1
    when 'D', 'E', 'X' then -1
    else 0
    end
  end

  def population_importance
    case @population
    when ..6 then -1
    when 9.. then 1
    else 0
    end
  end

  def tech_level_importance
    case @tech_level
    when ..8 then -1
    when 16.. then 2
    when 10.. then 1
    else 0
    end
  end

  def base_importance
    importance = 0
    importance += 1 if @bases.without(CORSAIR_BASE).size >= 2
    importance += 1 if @bases.include?(WAYSTATION)
    importance
  end

  def tech_level_trade_modifier
    case @tech_level
    when ..1 then -1
    when 15.. then 3
    when 9.. then 2
    when 5.. then 1
    else 0
    end
  end
end
