# The technology of a world, or of a faction of one, given as `stellar_object`.
tl_code = stellar_object.tech_level_code
tl_main = tl_index[tl_code]
tl_data = stellar_object.tech_level&.to_h || {}

json.label      'Tech Level'
json.code       tl_code
json.descriptor tl_main&.descriptor
{
  'energy'            => 'Energy',
  'electronics'       => 'Electronics',
  'manufacturing'     => 'Manufacturing',
  'medical'           => 'Medical',
  'environmental'     => 'Environmental',
  'land'              => 'Land Transport',
  'sea'               => 'Water Transport',
  'air'               => 'Air Transport',
  'space'             => 'Space Transport',
  'personal_military' => 'Personal Military',
  'heavy_military'    => 'Heavy Military'
}.each do |key, label|
  cap_code = tl_data[key]
  next unless cap_code
  rec = tl_index[cap_code]
  json.set! key do
    json.label       label
    json.code        cap_code
    json.description rec&.public_send(key)
  end
end
