# The government of a world, or of a faction of one, given as `stellar_object`. `gov` is its Government row.
json.label 'Government'
json.code  stellar_object.government_code
if gov
  json.type        gov.government_type
  json.description gov.description
end
judicial    = stellar_object.government_judicial
executive   = stellar_object.government_executive
legislative = stellar_object.government_legislative
if judicial || executive || legislative
  json.structure do
    json.label 'Structure'
    if judicial
      json.judicial do
        json.label       'Judicial'
        json.code        judicial
        json.description StellarObjectsHelper::GOVERNMENT_STRUCTURE_DESCRIPTIONS[judicial]
      end
    end
    if executive
      json.executive do
        json.label       'Executive'
        json.code        executive
        json.description StellarObjectsHelper::GOVERNMENT_STRUCTURE_DESCRIPTIONS[executive]
      end
    end
    if legislative
      json.legislative do
        json.label       'Legislative'
        json.code        legislative
        json.description StellarObjectsHelper::GOVERNMENT_STRUCTURE_DESCRIPTIONS[legislative]
      end
    end
  end
end
authority      = stellar_object.government_authority
centralisation = stellar_object.government_centralisation
if authority || centralisation
  json.characteristics do
    json.label 'Characteristics'
    if authority
      json.authority do
        json.label       'Authority'
        json.code        authority
        json.description StellarObjectsHelper::GOVERNMENT_AUTHORITY_DESCRIPTIONS[authority]
      end
    end
    if centralisation
      json.centralisation do
        json.label       'Centralisation'
        json.code        centralisation
        json.description StellarObjectsHelper::GOVERNMENT_CENTRALISATION_DESCRIPTIONS[centralisation]
      end
    end
  end
end
