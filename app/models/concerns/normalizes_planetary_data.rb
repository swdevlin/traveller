# frozen_string_literal: true

module NormalizesPlanetaryData
  extend ActiveSupport::Concern

  BOOLEAN_TYPE = ActiveModel::Type::Boolean.new

  FLOAT_FIELDS = %i[
    period
    rotation
    density
    gravity
    temperature
    axial_tilt
    albedo
    greenhouse
    sidereal_day
    solar_day
  ].freeze

  INTEGER_FIELDS = %i[
    habitability_rating
    biomass_rating
    biocomplexity_rating
    biodiversity_rating
    compatibility_rating
    resource_rating
    berthing_cost
    refined_fuel_cost
    unrefined_fuel_cost
  ].freeze

  BOOLEAN_FIELDS = %i[
    retrograde
    twilight_zone
    native_sophont
    extinct_sophont
  ].freeze

  included do
    after_initialize :normalize_data_types
    before_validation :normalize_data_types
  end

  def normalize_data_types
    cast_fields(FLOAT_FIELDS, :to_f)
    cast_fields(INTEGER_FIELDS, :to_i)
    cast_boolean_fields(BOOLEAN_FIELDS)
  end

  private

  # This runs on every load (after_initialize), so call a setter only when the value
  # needs casting: data written through these casts is already normal, and the
  # store_accessor setters are slow enough to dominate loading a sector's worlds.
  def cast_fields(fields, method_name)
    fields.each do |field|
      value = public_send(field)
      cast = value.presence&.public_send(method_name)
      public_send(:"#{field}=", cast) unless cast.eql?(value)
    end
  end

  def cast_boolean_fields(fields)
    fields.each do |field|
      value = public_send(field)
      cast = BOOLEAN_TYPE.cast(value)
      cast = false if cast.nil?
      public_send(:"#{field}=", cast) unless cast.eql?(value)
    end
  end
end
