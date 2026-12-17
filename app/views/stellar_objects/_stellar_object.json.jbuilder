json.extract! stellar_object,
              :id, :type, :name, :uwp, :size_code,
              :orbit, :orbit_x, :orbit_y, :orbit_sequence,
              :au, :mass, :diameter, :inclination, :eccentricity,
              :effective_hzco_deviation, :survey_index, :detect_si,
              :parsec_id, :star_system_id, :orbiting_id, :allegiance_id,
              :tidal_lock_target_id, :companion_id,
              :created_at, :updated_at

# bodies created or edited in the UI (e.g. moons, which OrbitSequenceAssigner skips) can have no
# orbit_sequence, and the starmap decoder requires a string
json.orbit_sequence stellar_object.orbit_sequence || ''
json.partial! 'api/records', record: stellar_object
json.reference_url stellar_object.effective_reference_url(current_campaign)
json.tidal_lock_target_type stellar_object.tidal_lock_target&.type
json.tidal_lock_target_name stellar_object.tidal_lock_target&.display_name
json.tidal_effect stellar_object.tidal_effect
json.solar_day_description stellar_object.solar_day_description if stellar_object.respond_to?(:solar_day_description)

deep_snake = ->(val) {
  case val
  when Hash  then val.transform_keys { |k| StellarObjectsHelper.snake_key(k) }.transform_values(&deep_snake)
  when Array then val.map(&deep_snake)
  else val
  end
}
# periapsis_temperature/apoapsis_temperature are served via the accessor methods below
# instead, since those fall back to an estimate for bodies the generator didn't send them for.
# majorCityPopulations is served as population.cities (named) instead.
stellar_data = stellar_object.data&.except('periapsis_temperature', 'apoapsis_temperature')
if stellar_data&.dig('population').is_a?(Hash)
  stellar_data = stellar_data.merge('population' => stellar_data['population'].except('majorCityPopulations'))
end
stellar_data&.each { |key, value| json.set! StellarObjectsHelper.snake_key(key), deep_snake.call(value) }

if stellar_object.respond_to?(:periapsis_temperature)
  json.current_temperature stellar_object.current_temperature
  json.periapsis_temperature stellar_object.periapsis_temperature
  json.apoapsis_temperature stellar_object.apoapsis_temperature
end

render_context = local_assigns[:render_context] || {}

star_system = render_context[:star_system] || StarSystem.find_by(id: stellar_object.star_system_id)
parsec = render_context[:parsec] || stellar_object.parsec || star_system&.parsec
subsector = render_context[:subsector] || parsec&.subsector
sector = render_context[:sector] || parsec&.sector

json.hex parsec&.hex_code
json.star_system_name star_system&.display_name
json.subsector_name subsector&.name
json.sector_name sector&.name

if stellar_object.allegiance
  json.allegiance do
    json.code stellar_object.allegiance.code
    json.name stellar_object.allegiance.name
  end
end

json.orbit_position do
  json.x stellar_object.orbit_x || 0.0
  json.y stellar_object.orbit_y || 0.0
end
json.periapsis stellar_object.periapsis
json.apoapsis stellar_object.apoapsis
json.orbit_type stellar_object.orbit_type if stellar_object.respond_to?(:orbit_type)
json.is_moon stellar_object.is_a?(Moon)
json.orbiting_name stellar_object.orbiting&.display_name

shadow_km = stellar_object.effective_jump_shadow_km
if shadow_km&.positive?
  shadow_source = stellar_object.effective_jump_shadow_source
  json.jump_shadow do
    json.distance_km shadow_km.round
    json.source_id shadow_source&.id
    json.source_name shadow_source&.display_name
    json.travel_times do
      (1..6).each { |g| json.set! "#{g}g", flip_burn_travel_time_hours(shadow_km, g)&.round(2) }
    end
  end
else
  json.jump_shadow nil
end

json.star_system_map_url signed_map_url(map_star_system_path(star_system)) if star_system
planet_map = stellar_object.try(:planet_map)
has_map = planet_map&.webp&.attached?
json.map_url has_map ? signed_map_url(map_stellar_object_path(stellar_object)) : nil
json.url stellar_object_url(stellar_object, format: :json)

sophont = stellar_object.native_sophont ? stellar_object.sophont : nil
if sophont
  json.sophont do
    json.partial! 'sophonts/sophont', sophont: sophont
  end
end

extinct_sophont_record = stellar_object.extinct_sophont_record
if extinct_sophont_record
  json.extinct_sophont_record do
    json.partial! 'sophonts/sophont', sophont: extinct_sophont_record
  end
end

if stellar_object.is_a?(HasUwp)
  json.partial! 'stellar_objects/uwp_details', stellar_object: stellar_object, render_context: render_context
end
