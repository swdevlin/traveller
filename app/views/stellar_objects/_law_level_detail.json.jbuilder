# The laws of a world, or of a faction of one, given as `stellar_object`.
json.label 'Law Level'
json.code  stellar_object.law_level_code
json.sub_classifications do
  json.label 'Sub-Classifications'
  [
    ['weapons_and_armour', 'Weapons & Armour', :law_level_weapons_and_armour, :weapons],
    ['criminal_law',       'Criminal Law',     :law_level_criminal_law,       :criminal_law],
    ['economic_law',       'Economic Law',     :law_level_economic_law,       :economic_law],
    ['private_law',        'Private Law',      :law_level_private_law,        :private_law],
    ['personal_rights',    'Personal Rights',  :law_level_personal_rights,    :personal_law]
  ].each do |json_key, label, accessor, law_col|
    sub_code = stellar_object.send(accessor)
    next unless sub_code
    record = law_index[sub_code]
    json.set! json_key do
      json.label       label
      json.code        sub_code
      json.description record&.public_send(law_col)
    end
  end
end
json.characteristics do
  json.label 'Characteristics'
  unif = stellar_object.law_level_uniformity
  if unif.present?
    json.uniformity do
      json.label       'Law Uniformity'
      json.code        unif
      json.description StellarObjectsHelper::LAW_UNIFORMITY_DESCRIPTIONS[unif]
    end
  end
  jud = stellar_object.law_level_judicial_system
  if jud.present?
    json.judicial_system do
      json.label       'Judicial System'
      json.code        jud
      json.description StellarObjectsHelper::LAW_JUDICIAL_SYSTEM_DESCRIPTIONS[jud]
    end
  end
  unless stellar_object.law_level_death_penalty.nil?
    json.death_penalty do
      json.label 'Death Penalty'
      json.value stellar_object.law_level_death_penalty
    end
  end
  unless stellar_object.law_level_presumed_innocence.nil?
    json.presumed_innocence do
      json.label 'Presumed Innocence'
      json.value stellar_object.law_level_presumed_innocence
    end
  end
  unless stellar_object.law_level_econometric_infractions_administrative.nil?
    json.econometric_infractions_administrative do
      json.label 'Econometric Infractions Administrative'
      json.value stellar_object.law_level_econometric_infractions_administrative
    end
  end
end
