# frozen_string_literal: true

# The edit forms show the orbit, eccentricity and inclination rounded (see DisplayPrecision), and submit them with
# every save, whatever was edited. Taking the rounded value would change the orbit on every save, losing its
# precision and setting off the work that follows a change of orbit (renumbering the system, recalculating its orbital
# positions). So a value submitted exactly as the form showed it is taken as unedited, and the stored value is kept.
module KeepsUneditedPrecision
  extend ActiveSupport::Concern

  # The decimal places the edit forms show these to.
  EDIT_PRECISION = 5
  ATTRIBUTES = %i[orbit eccentricity inclination].freeze

  included do
    ATTRIBUTES.each do |name|
      define_method(:"#{name}=") do |value|
        super(unedited?(name, value) ? self[name] : value)
      end
    end
  end

  private

  def unedited?(name, value)
    current = self[name]
    value.is_a?(String) && !current.nil? && value.strip == DisplayPrecision.format(current, precision: EDIT_PRECISION)
  end
end
