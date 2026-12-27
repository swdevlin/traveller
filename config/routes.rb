Rails.application.routes.draw do
  # Public routes — no campaign slug
  root 'marketing#index'
  resource :session, only: %i[new create destroy]
  resources :registrations, only: %i[new create]
  resources :passwords, param: :token, only: %i[new create edit update]
  resource :account_deletion, only: %i[new destroy]
  resources :campaigns, only: %i[new create show] do
    collection do
      get :search_sectors
    end
  end
  resource :tour_completion, only: [:create]

  get '/fairuse', to: 'marketing#fairuse'
  get '/subsector-generator', to: 'marketing#subsector_generator', as: :subsector_generator
  get '/sitemap.xml', to: 'sitemaps#show', as: :sitemap, defaults: { format: 'xml' }
  get '/deltas',  to: 'release_notes#index'
  get '/deltas/feed', to: 'release_notes#feed', as: :deltas_feed, defaults: { format: 'rss' }
  get '/help',       to: 'help#index'
  get '/help/:page', to: 'help#show',  as: :help_page

  get '/api',             to: 'api_docs#show', as: :api_docs
  get '/api/openapi.yml', to: 'api_docs#spec', as: :api_spec, defaults: { format: 'yml' }

  get 'up' => 'rails/health#show', as: :rails_health_check

  mount MissionControl::Jobs::Engine, at: '/jobs'
  # Mounted at the top level (not inside `namespace :admin`) even though the
  # path is under /admin/faultline: Faultline's own bundled views hardcode
  # route helper calls like `faultline.error_groups_path`, which only exist
  # when the engine's generated route-helper proxy is named plain "faultline"
  # (Rails prefixes that proxy name with the enclosing namespace, e.g.
  # "admin_faultline", if mounted inside `namespace :admin do...end`, which
  # breaks those views). Admin-only access is enforced by Faultline's own
  # `authenticate_with` config (config/initializers/faultline.rb), not by
  # routing.
  mount Faultline::Engine, at: '/admin/faultline'

  namespace :admin do
    root to: 'dashboard#index'
    resource :metrics, only: :show

    resources :rulebooks do
      member do
        post :import
        post :rebuild_search_vectors
        patch :toggle_searchable
      end
      resources :rulebook_pages, only: %i[index show update] do
        collection { get :mapping }
      end
    end
  end

  # Campaign-scoped routes — all prefixed with /c/:campaign_slug. The constraint mirrors the
  # Campaign slug format, so junk slugs (e.g. a crawler requesting an unrendered `${campaignSlug}`
  # template literal) 404 instead of crashing the root redirect with URI::InvalidURIError.
  scope '/c/:campaign_slug', constraints: { campaign_slug: /[a-z0-9][a-z0-9-]*/ } do
    get '/', to: redirect { |params, _req| "/c/#{params[:campaign_slug]}/sectors" }, as: :campaign_root
    get 'starmap', to: 'starmaps#show', as: :campaign_starmap
    # What the starmap loads as it is used. For the starmap only; the documented API is under /api.
    get 'starmap/data/hex', to: 'starmap_data/hexes#show', defaults: { format: :json }
    get 'starmap/data/objects/:id', to: 'starmap_data/objects#show', defaults: { format: :json }
    get 'starmap/data/objects/:id/moons', to: 'starmap_data/objects#moons', defaults: { format: :json }
    get 'starmap/data/objects/:id/planetoids', to: 'starmap_data/objects#planetoids', defaults: { format: :json }
    # The starmap for an iframe on another site (Foundry VTT), and what it loads: the reads the starmap makes, by the
    # controllers it always uses. embedded makes them ignore the caller's session, so only the API token gives referee access
    # (EmbeddedRequest). Only add reads here. A new read the starmap makes must be added too.
    get 'starmap/embed', to: 'starmap_embeds#show', as: :campaign_starmap_embed, defaults: { embedded: true }
    scope 'starmap/embed', as: :starmap_embed, defaults: { embedded: true, format: :json } do
      get 'referee', to: 'starmap_data/referees#show', as: :referee
      get 'starmap/data/hex', to: 'starmap_data/hexes#show'
      get 'starmap/data/objects/:id', to: 'starmap_data/objects#show', as: :object
      get 'starmap/data/objects/:id/moons', to: 'starmap_data/objects#moons', as: :object_moons
      get 'starmap/data/objects/:id/planetoids', to: 'starmap_data/objects#planetoids', as: :object_planetoids
      get 'api/sectors', to: 'api/sectors#index'
      get 'api/regions', to: 'api/regions#index'
      get 'api/jumps', to: 'api/jump_logs#index'
      get 'api/ships', to: 'api/ships#index'
      get 'api/star_systems', to: 'api/star_systems#search'
      get 'api/star_systems/:id/ship_traffic', to: 'api/star_systems#ship_traffic', as: :ship_traffic
      get 'api/stellar_objects/:id/cities', to: 'api/stellar_objects#cities', as: :cities
      get 'api/stellar_objects/:id/factions/:designation/nations', to: 'api/stellar_objects#nations', as: :faction_nations
      get 'api/jump_route_links', to: 'api/jump_route_links#index'
      get 'api/jump_routes', to: 'api/jump_routes#index'
      get 'api/rogues', to: 'api/rogues#index'
      get 'api/map_labels', to: 'api/map_labels#index'
      get 'api/star_map', to: 'api/star_map#index'
      get 'api/search', to: 'api/search#query'
      get 'api/route_plan', to: 'api/route_plans#plan'
      get 'api/travel_zones', to: 'api/travel_zones#index'
      get 'api/rulebooks/search', to: 'rulebook_search#index'
      # For the referee only: each needs the API token.
      get 'api/survey_overlays', to: 'api/survey_overlays#index'
      get 'api/passenger_traffic', to: 'api/passenger_traffic#calculate'
      get 'api/freight_traffic', to: 'api/freight_traffic#calculate'
      get 'api/mail_traffic', to: 'api/mail_traffic#calculate'
      get 'api/star_systems/:id/passenger_traffic', to: 'api/passenger_traffic#system', as: :passenger_traffic_system
      get 'api/star_systems/:id/freight_traffic', to: 'api/freight_traffic#system', as: :freight_traffic_system
      get 'api/star_systems/:id/mail_traffic', to: 'api/mail_traffic#system', as: :mail_traffic_system
      get 'api/star_systems/:id/trade_goods/availability', to: 'api/trade_goods#availability', as: :trade_goods_availability
      get 'api/star_systems/:id/trade_goods/prices', to: 'api/trade_goods#prices', as: :trade_goods_prices
      get 'api/star_systems/:id/trade_synergies', to: 'api/trade_synergies#show', as: :trade_synergies
    end
    namespace :api do
      resources :sectors, only: :index, defaults: { format: :json }
      resources :subsectors, only: :show, defaults: { format: :json }
      resources :regions, only: :index, defaults: { format: :json }
      resources :parsecs, only: :index
      get 'parsecs/:id', to: 'parsecs#show', defaults: { format: :json }
      patch 'parsecs/:id', to: 'parsecs#update', defaults: { format: :json }
      get  'jumps',       to: 'jump_logs#index', defaults: { format: :json }
      post 'jumps',       to: 'jump_logs#create', defaults: { format: :json }
      patch 'jumps/:id',  to: 'jump_logs#update', as: :jump, defaults: { format: :json }
      delete 'jumps/:id', to: 'jump_logs#destroy', defaults: { format: :json }
      resources :ships, only: %i[index show], defaults: { format: :json }
      get 'star_systems', to: 'star_systems#search', defaults: { format: :json }
      get 'star_systems/:id', to: 'star_systems#show', defaults: { format: :json }
      patch 'star_systems/:id', to: 'star_systems#update', defaults: { format: :json }
      get 'star_systems/:id/passenger_traffic', to: 'passenger_traffic#system', as: :star_system_passenger_traffic, defaults: { format: :json }
      get 'star_systems/:id/freight_traffic', to: 'freight_traffic#system', as: :star_system_freight_traffic, defaults: { format: :json }
      get 'star_systems/:id/mail_traffic', to: 'mail_traffic#system', as: :star_system_mail_traffic, defaults: { format: :json }
      get 'star_systems/:id/trade_goods/availability', to: 'trade_goods#availability', as: :star_system_trade_goods_availability, defaults: { format: :json }
      get 'star_systems/:id/trade_goods/prices', to: 'trade_goods#prices', as: :star_system_trade_goods_prices, defaults: { format: :json }
      get 'star_systems/:id/trade_synergies', to: 'trade_synergies#show', as: :star_system_trade_synergies, defaults: { format: :json }
      get 'star_systems/:id/ship_traffic', to: 'star_systems#ship_traffic', defaults: { format: :json }
      get 'stellar_objects/:id', to: 'stellar_objects#show', defaults: { format: :json }
      get 'stellar_objects/:id/moons', to: 'stellar_objects#moons', as: :stellar_object_moons, defaults: { format: :json }
      get 'stellar_objects/:id/planetoids', to: 'stellar_objects#planetoids', as: :stellar_object_planetoids, defaults: { format: :json }
      get 'stellar_objects/:id/cities', to: 'stellar_objects#cities', as: :stellar_object_cities, defaults: { format: :json }
      get 'stellar_objects/:id/factions/:designation/nations', to: 'stellar_objects#nations',
                                                                as: :stellar_object_faction_nations, defaults: { format: :json }
      get 'stars/:id/orbit_map', to: 'star_orbit_maps#show', as: :star_orbit_map, defaults: { format: :svg }
      get 'map', to: 'map#show'
      get 'jump_route_links', to: 'jump_route_links#index', defaults: { format: :json }
      resources :jump_routes, only: %i[index update destroy], defaults: { format: :json }
      resources :survey_overlays, only: %i[index create update destroy], defaults: { format: :json }
      get 'rogues',        to: 'rogues#index',        defaults: { format: :json }
      get 'map_labels',    to: 'map_labels#index',    defaults: { format: :json }
      get 'star_map',      to: 'star_map#index',      defaults: { format: :json }
      get 'search',        to: 'search#query',        defaults: { format: :json }
      get 'subsector_at',  to: 'subsector_lookup#show', defaults: { format: :json }
      get  'route_plan',         to: 'route_plans#plan',    defaults: { format: :json }
      post 'route_plan/save',    to: 'route_plans#save',    defaults: { format: :json }
      get  'passenger_traffic',        to: 'passenger_traffic#calculate', defaults: { format: :json }
      get  'freight_traffic',        to: 'freight_traffic#calculate', defaults: { format: :json }
      get  'mail_traffic',        to: 'mail_traffic#calculate', defaults: { format: :json }
      resources :travel_zones, only: :index, defaults: { format: :json }
      get 'rulebooks', to: 'rulebooks#index', defaults: { format: :json }
      get 'rulebooks/search', to: '/rulebook_search#index', as: :rulebook_search, defaults: { format: :json }
    end

    resources :jump_logs

    resources :jump_route_links, only: %i[create destroy]

    resources :jump_routes do
      member do
        get :export_links
        get :export_path
        get :map
        get :statistics
      end
      resource :jump_route_import, only: %i[new create]
    end

    resources :ships do
      collection do
        get :new_modal
      end
    end

    resources :regions do
      member do
        get  :import_hexes
        post :upload_hexes
        get  :download_csv
        get  :statistics
      end
    end

    resources :survey_overlays

    get 'object_tags', to: 'object_tags#show', as: :object_tags
    post 'object_tags', to: 'object_tags#create'
    delete 'object_tags', to: 'object_tags#destroy'

    get 'tags/show', to: 'tags#show', as: :tag
    get 'tags/edit', to: 'tags#edit', as: :edit_tag
    get 'tags', to: 'tags#index', as: :tags
    patch 'tags', to: 'tags#update'
    delete 'tags', to: 'tags#destroy'

    resources :system_queries

    resources :tech_levels
    resources :governments
    resources :law_levels
    resources :facilities
    resources :travel_zones

    resources :trade_codes do
      collection do
        post 'import_t5'
      end
    end

    resource :trade_goods, only: %i[edit update]
    resource :trade_settings, only: %i[edit update]

    resources :stellar_objects do
      member do
        post :regenerate_characteristics
        post :generate_map
        post :upload_map
        delete :clear_map
        get  :map
        get  :survey_form
        get  :daily_traffic
        post :generate_daily_traffic
        get  :moon_orbit_map
        get  :moon_orbit_map_modal
        get   :move_modal
        patch :move
      end
      resources :cities, only: %i[index new create edit update destroy], shallow: true
      resources :factions, except: :index, shallow: true do
        post :generate, on: :collection
        patch :host_starport, on: :member
      end
      resources :faction_relationships, only: %i[new create edit update destroy], shallow: true
      resources :moons, only: %i[new create]
      resources :planetoids, only: %i[new create]
      resources :rings, only: %i[new create edit update destroy], shallow: true
    end

    resources :social_characteristics_presets, only: %i[index create destroy]

    resources :allegiances do
      collection do
        post 'import_from_traveller_map'
        get 'table'
        get 'search'
      end
      member do
        patch 'toggle_known'
        get   'statistics'
      end
    end

    resources :parsecs, only: %i[index show edit update] do
      resources :rogues, only: %i[new create index destroy]
      resources :star_systems, only: %i[new create index destroy]
      member do
        post :clear
        get :star_systems_table
      end
    end

    resources :star_systems do
      member do
        get  :replace
        post :do_replace
        post :derive_build
        post :generate_maps
        get  :advance_orbits_modal
        post :advance_orbits
        get  :map
        get  :handout
        get  :survey_form
        get  :class_ii_survey_form
        get  :select_main_world
        patch :set_main_world
        patch :update
        get  :edit_bases
        post :update_bases
        get  :edit_trade_codes
        post :update_trade_codes
        get  :assign_social_characteristics
        post :apply_social_characteristics
        get  :link_modal
        get  :quick_link
        get  :jump_map
        get  :jump_map_modal
        get   :move_modal
        patch :move
      end
    end

    resources :stars, only: %i[index show edit update destroy] do
      resources :gas_giants, only: %i[new create]
      resources :planetoid_belts, only: %i[new create]
      resources :terrestrial_planets, only: %i[new create]
      collection do
        get :lookup
      end
      member do
        get :map
        get :orbit_map
        get :orbit_map_modal
        get :survey_form
      end
    end

    resources :subsectors, only: %i[index show edit update] do
      member do
        post :clear
        get  :populate, as: :populate
        post :generate,  as: :generate
        get  :star_systems_table
        post :load_defaults
        get  :defaults_source
        post :upload_t5
        match :derive_build, via: %i[post patch]
        get :map
        get :strategic_map
        get :resource_map
        get :heat_map
        get :tech_level_map
        get :habitability_map
        get :government_map
        get :statistics
      end
      resources :rogues, only: %i[new create index destroy]
      resources :star_systems, only: %i[new create index destroy]
    end

    resources :sectors do
      collection do
        get :new_modal
        get :new_from_traveller_map
        get :new_from_default
        post :regenerate_all
        post :populate_empty
      end
      member do
        post :clear
        post :generate,  as: :generate
        post :load_defaults
        post :upload_t5
        post :import_jump_routes
        get  :defaults_source
        get  :map
        get  :map_image
        get  :poster
        get  :statistics
      end
      resources :rogues, only: %i[index new create destroy]
      resources :star_systems, only: %i[new create index destroy]
    end

    get '/search',              to: 'search#query'
    resource :route_plan, only: [:new] do
      collection do
        post :save
        delete :clear
      end
    end
    resource :commerce, only: [:show], controller: 'commerce'
    post '/languages/generate', to: 'languages#generate', as: :generate_languages
    get  '/languages/word',     to: 'languages#word',     as: :language_word
    resources :languages, except: [:show] do
      get :download, on: :member
    end
    resources :sophonts do
      get :picture, on: :member
    end
    get '/data-cores', to: 'data_cores#index', as: :data_cores

    get 'library/search',      to: 'rulebook_search#index', as: :rulebook_search
    get 'library/search/more', to: 'rulebook_search#more',  as: :more_rulebook_search

    get   'library', to: 'library#index', as: :library
    patch 'library/:rulebook_id/toggle_enabled',           to: 'library#toggle_enabled',           as: :toggle_enabled_library
    patch 'library/:rulebook_id/toggle_player_searchable', to: 'library#toggle_player_searchable', as: :toggle_player_searchable_library
    resource :campaign_settings, only: %i[show edit update], path: 'settings/campaign' do
      post :populate_deepnight
      post :assign_builds
      post :generate_all_sectors_map
      post :regenerate_api_token
    end

    get 'all_sectors_map', to: 'all_sectors_maps#show', as: :campaign_all_sectors_map
  end
end
