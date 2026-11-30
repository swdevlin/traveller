# frozen_string_literal: true

# Number formatting shared by the rows of the IISS survey forms: values come out as strings ready to print, with
# BLANK standing in for anything the record does not hold.
#
# Periods shorter than a year are given in days (`d`), longer ones in years (`y`).
module SurveyFormatting
  include ActionView::Helpers::NumberHelper

  BLANK = '—'
  DAYS_PER_YEAR = 365.25
  MASS_PRECISION = 3
  PERIOD_PRECISION = 3
  # Periods this long are shown to the nearest year.
  WHOLE_YEARS_FROM = 100

  private

  # With `whole_days`, a period in days is to the nearest day.
  def period(days, whole_days: false)
    return BLANK if days.nil?

    return "#{whole_days ? whole(days) : decimal(days, PERIOD_PRECISION)}d" if days < DAYS_PER_YEAR

    years = days / DAYS_PER_YEAR
    text = years >= WHOLE_YEARS_FROM ? whole(years) : decimal(years, PERIOD_PRECISION)
    "#{text}y"
  end

  def whole(value)
    value.nil? ? BLANK : number_with_delimiter(value.round)
  end

  # Matches the star page: rounded, trailing zeros dropped, and a value too small to show kept to a significant figure.
  def decimal(value, precision = 2)
    return BLANK if value.nil?

    number_with_delimiter(ApplicationController.helpers.format_precision(value, precision: precision))
  end
end
