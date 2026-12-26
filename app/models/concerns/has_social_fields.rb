# frozen_string_literal: true

# The parts of a government, law level and tech level as attributes a form can read and write, for a world and for a
# faction of one. The includer supplies `government`, `law_level` and `tech_level`, and their writers.
module HasSocialFields
  def government_code
    government&.code
  end

  def government_code=(val)
    gov = government || Governance.new
    gov.code = val.present? ? val.to_i : nil
    self.government = gov
  end

  def government_authority      = government&.authority
  def government_centralisation = government&.centralisation
  def government_judicial       = government&.judicial
  def government_executive      = government&.executive
  def government_legislative    = government&.legislative

  def government_authority=(val)
    gov = government || Governance.new
    gov.authority = val.presence
    self.government = gov
  end

  def government_centralisation=(val)
    gov = government || Governance.new
    gov.centralisation = val.presence
    self.government = gov
  end

  def government_judicial=(val)
    gov = government || Governance.new
    gov.judicial = val.presence
    self.government = gov
  end

  def government_executive=(val)
    gov = government || Governance.new
    gov.executive = val.presence
    self.government = gov
  end

  def government_legislative=(val)
    gov = government || Governance.new
    gov.legislative = val.presence
    self.government = gov
  end

  def law_level_code
    law_level&.code
  end

  def law_level_code=(val)
    ll = law_level || LegalSystem.new
    ll.code = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_private_law        = law_level&.private_law
  def law_level_criminal_law       = law_level&.criminal_law
  def law_level_economic_law       = law_level&.economic_law
  def law_level_personal_rights    = law_level&.personal_rights
  def law_level_weapons_and_armour = law_level&.weapons_and_armour
  def law_level_uniformity         = law_level&.uniformity
  def law_level_judicial_system    = law_level&.judicial_system
  def law_level_death_penalty      = law_level&.death_penalty
  def law_level_presumed_innocence = law_level&.presumed_innocence
  def law_level_econometric_infractions_administrative = law_level&.econometric_infractions_administrative

  def law_level_weapons_and_armour=(val)
    ll = law_level || LegalSystem.new
    ll.weapons_and_armour = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_criminal_law=(val)
    ll = law_level || LegalSystem.new
    ll.criminal_law = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_economic_law=(val)
    ll = law_level || LegalSystem.new
    ll.economic_law = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_private_law=(val)
    ll = law_level || LegalSystem.new
    ll.private_law = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_personal_rights=(val)
    ll = law_level || LegalSystem.new
    ll.personal_rights = val.present? ? val.to_i : nil
    self.law_level = ll
  end

  def law_level_uniformity=(val)
    ll = law_level || LegalSystem.new
    ll.uniformity = val.presence
    self.law_level = ll
  end

  def law_level_judicial_system=(val)
    ll = law_level || LegalSystem.new
    ll.judicial_system = val.presence
    self.law_level = ll
  end

  def law_level_death_penalty=(val)
    ll = law_level || LegalSystem.new
    ll.death_penalty = val
    self.law_level = ll
  end

  def law_level_presumed_innocence=(val)
    ll = law_level || LegalSystem.new
    ll.presumed_innocence = val
    self.law_level = ll
  end

  def law_level_econometric_infractions_administrative=(val)
    ll = law_level || LegalSystem.new
    ll.econometric_infractions_administrative = val
    self.law_level = ll
  end

  def tech_level_code = tech_level&.code

  def tech_level_code=(val)
    tl = tech_level || Technology.new
    tl.code = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_energy           = tech_level&.energy
  def tech_level_electronics      = tech_level&.electronics
  def tech_level_manufacturing    = tech_level&.manufacturing
  def tech_level_medical          = tech_level&.medical
  def tech_level_environmental    = tech_level&.environmental
  def tech_level_land             = tech_level&.land
  def tech_level_sea              = tech_level&.sea
  def tech_level_air              = tech_level&.air
  def tech_level_space            = tech_level&.space
  def tech_level_personal_military = tech_level&.personal_military
  def tech_level_heavy_military   = tech_level&.heavy_military

  def tech_level_energy=(val)
    tl = tech_level || Technology.new
    tl.energy = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_electronics=(val)
    tl = tech_level || Technology.new
    tl.electronics = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_manufacturing=(val)
    tl = tech_level || Technology.new
    tl.manufacturing = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_medical=(val)
    tl = tech_level || Technology.new
    tl.medical = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_environmental=(val)
    tl = tech_level || Technology.new
    tl.environmental = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_land=(val)
    tl = tech_level || Technology.new
    tl.land = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_sea=(val)
    tl = tech_level || Technology.new
    tl.sea = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_air=(val)
    tl = tech_level || Technology.new
    tl.air = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_space=(val)
    tl = tech_level || Technology.new
    tl.space = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_personal_military=(val)
    tl = tech_level || Technology.new
    tl.personal_military = val.present? ? val.to_i : nil
    self.tech_level = tl
  end

  def tech_level_heavy_military=(val)
    tl = tech_level || Technology.new
    tl.heavy_military = val.present? ? val.to_i : nil
    self.tech_level = tl
  end
end
