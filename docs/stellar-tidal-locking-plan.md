# Stellar Tidal Locking — implementation plan (Rails)

Source spec: `stellar-tidal-locking-rails-plan.md`. This plan maps that spec onto the code as it is now. Read alongside the generator plan.

## Findings that shape the plan

- **`limitedMainWorldEccentricity` is a campaign setting, not a sector setting.** It lives in the `Campaign#settings` jsonb store and is injected in `GenerateSubsectorJob#perform` (line 38) and in `StarSystemsController` via `limited_main_world_eccentricity_options` (six call sites). We follow its *injection* pattern, but the *source* of the default is the sector.
- **Sector source values in use:** `manual` (column default), `traveller_map`, `deepnight`. "Uploaded/T5" is not a sector source. It is `Subsector#build_source = 'uploaded'` on a `manual` sector. So the source-default rule is simply: `traveller_map` → `excludeMainWorldAndOuterWorlds`, everything else → `unrestricted`.
- **`sectors` has no settings jsonb**, so a nullable `stellar_tidal_locking` string column is the right fit (the jsonb rule in CLAUDE.md does not apply).
- **A build-log mechanism already exists for subsectors only.** `GenerateSubsectorJob` writes `subsector.build_log = { 'build' => definition, 'defaults' => applied_defaults }`, and `applied_defaults` is computed automatically from keys added after submission. Standalone system generation has **no** Rails-side request log; `StarSystem#build_log` holds the generator's own `buildLog`.
- **TravellerMap builds are assigned in three places:** `CreateSubsectorJob#import_from_traveller_map`, `Subsector#load_travellermap_defaults!` (used by `SectorsController#load_defaults` and `SubsectorsController#load_defaults`), and `CreateInitialSectorJob` (creates a `traveller_map` sector). None of these need to write the setting into YAML. The sector's effective default covers them, which keeps `T5TabDelimitedParser` untouched as the spec requires.
- **All subsector generation goes through `GenerateSubsectorJob`** (`SubsectorsController#populate`, `SectorsController#generate`, `CreateSubsectorJob#queue_population`, `PopulateEmptySectorsJob`). One injection point covers them all.
- **Standalone generation paths** in `StarSystemsController`: `generate_empty…`, `generate_build_configuration_star_system`, `generate_random_star_system`, and the three branches of `generate_payload` (replace flow). All of them already merge the campaign option hashes.

## 1. Single source of truth — `app/domain/stellar_tidal_locking.rb`

This is a non-DB module, so it goes in `app/domain` (per the models-dir rule):

```ruby
module StellarTidalLocking
  UNRESTRICTED = 'unrestricted'
  EXCLUDE_MAIN_WORLD = 'excludeMainWorld'
  EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS = 'excludeMainWorldAndOuterWorlds'
  DISABLED = 'disabled'

  VALUES = [UNRESTRICTED, EXCLUDE_MAIN_WORLD, EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS, DISABLED].freeze
  LABELS = { UNRESTRICTED => 'Unrestricted', ... }.freeze
  GENERATOR_DEFAULT = UNRESTRICTED
  YAML_KEY = 'stellarTidalLocking'

  def self.default_for_source(source)
    source == 'traveller_map' ? EXCLUDE_MAIN_WORLD_AND_OUTER_WORLDS : GENERATOR_DEFAULT
  end
end
```

The schema, model validation, form options and help all read from this module.

## 2. Migration and Sector model

- Migration: `add_column :sectors, :stellar_tidal_locking, :string`. It is nullable with no default and no backfill. Apartment runs it per tenant automatically.
- `Sector`:
  - `validates :stellar_tidal_locking, inclusion: { in: StellarTidalLocking::VALUES }, allow_nil: true`
  - `normalizes :stellar_tidal_locking, with: -> { it.presence }`, so the blank "source default" option stores `nil`
  - `def default_stellar_tidal_locking = StellarTidalLocking.default_for_source(source)`
  - `def effective_stellar_tidal_locking = stellar_tidal_locking || default_stellar_tidal_locking`
- Add `:stellar_tidal_locking` to `SectorsController#sector_params`.
- Existing TravellerMap sectors (nil column) immediately get the restrictive effective default. No stored YAML or stellar objects are touched.
- Re-imports (`load_defaults`, `CreateSubsectorJob`) never write this column, so a referee's override survives reloads.

## 3. UI

- `app/views/sectors/_form.html.erb`: add a **Stellar Tidal Locking** `form.select` (class `edit-base`, wrapped in `application/edit_field`) with:
  - a blank option labelled `Source default (<label of sector.default_stellar_tidal_locking>)`
  - the four labelled values

  Add the suggested help sentence as `text-xs text-fg-muted` hint text. The form is used for both new and edit, so it is editable on TravellerMap sectors too. Check that `new_from_traveller_map` posts through the same params; if it doesn't render `_form`, add a hidden-or-visible field there, or rely on the nil default.
- `app/views/sectors/show.html.erb`: add a `data_block` showing the effective value, with "(source default)" appended when the column is nil.
- Subsector build display (`subsectors/show`, `subsectors/edit` / populate): where the build YAML is shown, add a one-line note when the root omits `stellarTidalLocking`, for example: "Stellar tidal locking: inherits *Exclude Main World and Outer Worlds* from the sector." Do not rewrite the YAML.
- No per-system column or control.

## 4. Build schema (`app/domain/build_config_schema.rb`)

Add `optional(:stellarTidalLocking).filled(:string, included_in?: StellarTidalLocking::VALUES)` to `SystemSchema`, `SingleSystemSchema` and `BuildConfigSchema`.

- `filled` rejects explicit `null`. `Params` does not coerce `true` to a string, so booleans fail with "must be a string". Confirm that `format_error` in `BuildConfigValidator` produces a path such as `systems[1].stellarTidalLocking must be one of: …`. If it doesn't, add a friendlier message there.
- Normalisation: `Subsector#normalize_config!` and `SubsectorsController#normalize_build_yaml` both round-trip every key, so the property is preserved. Add a test to lock that in.

## 5. Generation request

**Subsector (`GenerateSubsectorJob#perform`)**, next to the eccentricity line:

```ruby
config[:stellarTidalLocking] = subsector.sector.effective_stellar_tidal_locking unless config.key?(:stellarTidalLocking)
```

- Use `key?`, not `.nil?`. The job also receives YAML that was never validated (`CreateSubsectorJob`, `SectorsController#generate`), and we must not silently turn an explicit null into a default. No extra validation in the job: the generator rejects invalid values (decided).
- The value goes at the root only. Nested `systems`/`required` entries are left alone, and the generator handles inheritance.
- `applied_defaults` picks it up automatically, so `subsector.build_log['defaults']` records the effective sector value at generation time. The stored `subsector.build` is unchanged.

**Standalone (`StarSystemsController`)**: add `stellar_tidal_locking_options(parsec)` returning `{ 'stellarTidalLocking' => parsec.sector.effective_stellar_tidal_locking }`, falling back to `GENERATOR_DEFAULT` when the parsec has no sector. Merge it alongside `limited_main_world_eccentricity_options` at all six call sites: `reverse_merge!` for build-configuration paths (explicit YAML value wins), `merge` for the random/empty paths. Resolve the parsec at each site: `@parsec`/`star_system_params[:parsec_id]` for create, and the existing star system's parsec in the replace flow.

- No existing workflow feeds the parent subsector build into standalone generation, so per the spec we take only the sector value. Do not add subsector-build inheritance here.
- **Audit-log gap:** there is no Rails-side request log for standalone systems. The options are (a) accept the gap for this release, or (b) persist the applied defaults into `StarSystem#build_log` under a Rails-owned key (for example `'request_defaults'`). Decided: (a), accept the gap for this release.

`GeneratorService` needs no change; it serialises whatever hash it receives.

## 6. Exporters

- `SubsectorBuildConfigExporter#base_config`: emit `stellarTidalLocking` as the existing root value if present, otherwise `@subsector.sector.effective_stellar_tidal_locking`. Always writing an explicit root makes the export portable into a sector with a different default.
- System overrides: `build_systems` regenerates entries from the DB. Index the existing build's `systems` + `required` by `[x, y]` and copy `stellarTidalLocking` onto the matching exported entry.
- `StarSystemBuildConfigExporter`: emit the system's sector effective value at the root.
- Never infer the value from a planet's current tidal-lock state.
- Add a line to both help pages: exports are specifications, not reproductions of random rolls.

## 7. Help and documentation

- `app/views/help/subsector_build_specification.html.erb` and `star_system_build_specification.html.erb`: add the key to the example YAML and a `<dt>/<dd>` entry listing the four values, precedence (system > subsector > sector > `unrestricted`), source defaults, and the stellar-vs-satellite distinction. This is required by the build-config-schema help-sync rule.
- `app/views/subsectors/_build_help.html.erb`: short mention and example.
- Sector form help: `app/views/help/sectors_new.html.erb` (and `sectors_show.html.erb` for the displayed value).
- Release note via `/delta` when shipped, in user-visible terms only.

## 8. Non-goals (as per the spec)

No changes to existing systems, UWPs or trade codes. No validation of manually edited planets. No inference from trade codes. No rule logic in Rails. No response-contract changes. No Elm changes (this is not a stellar object display field).

## 9. Tests

| File | Cases |
|---|---|
| `test/models/sector_test.rb` | effective default per source (`traveller_map`, `manual`, `deepnight`); explicit value wins; blank normalises to nil; invalid value rejected |
| `test/domains/build_config_validator_test.rb` | all four values valid at root, `systems[]`, `required[]`, standalone; invalid string, boolean and `null` rejected with the key in the message (mirror the `limitedMainWorldEccentricity` block at ~1665) |
| `test/jobs/generate_subsector_job_test.rb` | injects the sector's effective value when omitted (TM → restrictive, manual → unrestricted); explicit root `unrestricted` beats a restrictive sector; nested overrides posted unchanged; `build_log['defaults']` contains the injected value and `build` is unchanged |
| `test/controllers/star_systems_controller_test.rb` | random/empty/build-config create inherit the sector value; explicit YAML value preserved (mirror tests at ~492) |
| `test/controllers/sectors_controller_test.rb` | update persists the override; blank resets it; `load_defaults` does not clear the override |
| `test/jobs/create_subsector_job_test.rb` | TM import leaves YAML without the key, and the generated request carries the restrictive default |
| exporter tests | explicit root and per-system overrides retained; effective root emitted when the build omits it |

Run the targeted files, then offer the full suite.

## 10. Rollout

No ordering constraint and no feature flag. Generators that don't know about `stellarTidalLocking` ignore it, so Rails can ship before or after the generator. Until the generator supports it, the setting simply has no effect.

## Decisions

1. **Spelling:** British English, per CLAUDE.md. This overrides the spec's Canadian spelling.
2. **Standalone audit log:** none. The gap is accepted for this release (§5).
3. **Unvalidated YAML in background jobs:** the generator rejects invalid values. There is no extra validation in `GenerateSubsectorJob` (§5).
4. **Rollout gating flag:** not needed. The generator ignores unknown settings (§10).
