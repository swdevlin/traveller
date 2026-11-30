# frozen_string_literal: true

# How a number is shown for reading and editing: rounded to a number of decimal places with trailing zeros dropped,
# and a value too small to show at that precision kept to one significant figure rather than shown as zero.
module DisplayPrecision
  module_function

  def format(value, precision: 2)
    return if value.nil?

    formatted = ActiveSupport::NumberHelper.number_to_rounded(value, precision: precision,
                                                                     strip_insignificant_zeros: true)
    return formatted unless formatted.to_f.zero? && !value.zero?

    ActiveSupport::NumberHelper.number_to_rounded(value, precision: 1, significant: true,
                                                         strip_insignificant_zeros: true)
  end
end
