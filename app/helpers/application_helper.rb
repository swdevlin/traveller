module ApplicationHelper
  # Classes for an item in an `application/actions_dropdown` menu. Pass danger: true for destructive items.
  ACTIONS_MENU_ITEM_CLASS = 'flex w-full items-start gap-2 px-4 py-2 text-left text-sm text-nav-fg no-underline hover:bg-dropdown-hover hover:text-nav-hover focus-visible:bg-dropdown-hover disabled:opacity-40 disabled:cursor-not-allowed disabled:hover:bg-transparent'.freeze

  def actions_menu_item_class(danger: false)
    danger ? ACTIONS_MENU_ITEM_CLASS.sub('text-nav-fg', 'text-danger-text') : ACTIONS_MENU_ITEM_CLASS
  end

  # Sectors offered as move destinations; memoised so a grid of rows queries once.
  def move_sector_options
    @move_sector_options ||= Sector.kept.order(:name).to_a
  end

  THEMES = {
    'dark' => { label: 'Dark', light: false },
    'light' => { label: 'Light', light: true },
    'aslan' => { label: 'Aslan', light: false },
    'bwap' => { label: 'Bwap', light: true },
    'darrian' => { label: 'Darrian', light: true },
    'deepnight' => { label: 'Deepnight', light: true },
    'droyne' => { label: 'Droyne', light: false },
    'hiver' => { label: 'Hiver', light: false },
    'imperium' => { label: 'Imperium', light: false },
    'kkree' => { label: "K'Kree", light: true },
    'solomani' => { label: 'Solomani', light: false },
    'swordworlds' => { label: 'Sword Worlds', light: false },
    'vargr' => { label: 'Vargr', light: false },
    'vegan' => { label: 'Vegan', light: false },
    'zhodani' => { label: 'Zhodani', light: true }
  }.freeze

  def current_theme
    @forced_theme || cookies[:theme].presence || 'dark'
  end

  def current_theme_light?
    THEMES.fetch(current_theme, THEMES['dark'])[:light]
  end

  def show_au?
    current_campaign&.show_orbit_number? != true
  end

  def show_orbit_number?
    current_campaign&.show_orbit_number? == true
  end

  # The campaign's scout service, for page headings: the IISS unless the referee has named their own.
  def scout_service_name
    current_campaign&.scout_service_name_or_default || Campaign::DEFAULT_SCOUT_SERVICE_NAME
  end

  def scout_service_abbreviation
    current_campaign&.scout_service_abbreviation_or_default || Campaign::DEFAULT_SCOUT_SERVICE_ABBREVIATION
  end

  def show_population_count?
    current_campaign&.homebrew? || current_campaign&.deepnight_revelation?
  end

  # The token covers the path without its extension (see UrlTokenVerification), so one
  # token is valid for every format of a map.
  def signed_map_url(path)
    uri = URI.parse(path)
    token = current_campaign.token_for(uri.path)
    separator = uri.query.present? ? '&' : '?'
    "#{request.base_url}#{path}#{separator}token=#{token}"
  end

  def contextual_help_path
    candidates = ["#{controller_name}_#{action_name}", controller_name]
    page = candidates.find { |name| lookup_context.template_exists?("help/#{name}", [], false) }
    page ? help_page_path(page) : help_path
  end

  def required_icon(model, attribute)
    validators = model.class.validators_on(attribute)
    return unless validators.any? { |v| v.is_a?(ActiveRecord::Validations::PresenceValidator) }

    tag.i(class: 'fa-thin fa-microchip ml-1 align-middle', aria: { hidden: true })
  end

  def format_traveller_date(year, day)
    return nil unless year

    day_str = format('%03d', day || 0)
    current_campaign&.traveller_date_format? != false ? "#{day_str}-#{year}" : "#{year}-#{day_str}"
  end

  def format_precision(value, precision: 2) = DisplayPrecision.format(value, precision: precision)
end
