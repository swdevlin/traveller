module FactionsHelper
  SMALLEST_SHARE = 0.001

  # A nation can be a tiny part of its world, and 0.0% would say it has nobody in it.
  def population_share_display(faction)
    share = faction.population_share
    return if share.nil?
    return 'under 0.1%' if share.positive? && share < SMALLEST_SHARE

    number_to_percentage(share * 100, precision: 1)
  end

  def coded_value(code, description)
    safe_join([tag.span(code, class: 'identifier-sm'), description].compact, ' ') if code.present?
  end

  def faction_link(faction)
    link_to faction.display_name, faction_path(faction), class: 'no-underline hover:underline', data: { turbo_frame: '_top' }
  end

  # A control tower after the name of the faction or nation that hosts the starport.
  def starport_marker(faction)
    return unless faction.hosts_starport?

    tag.i(class: 'fa-regular fa-tower-control starport-marker', role: 'img', aria: { label: 'Hosts the starport' },
          title: 'Hosts the starport')
  end

  # Such as "Zenobia (II.I)", or just "Nation II.I" for one without a name.
  def faction_reference(faction)
    faction.name.present? ? safe_join([faction_link(faction), " (#{faction.designation})"]) : faction_link(faction)
  end

  def host_starport_confirmation(nation)
    warning = 'Move the starport to this nation? '
    if nation.parent.hosts_starport?
      "#{warning}The world’s law level does not change, because the nation is in the same faction."
    else
      "#{warning}The world takes the law level of this nation’s faction, which changes its UWP."
    end
  end
end
