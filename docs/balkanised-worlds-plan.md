# Balkanised Worlds: implementation plan (generator and Rails)

Implements the World Builder's Handbook (WBH, May 2024 update) rules for worlds with Government code 7. Page numbers are the printed ones. "Generator" is the `system-generation` repository.

## Summary

Today a Government 7 world is generated as if it had one government. It gets a single centralisation, authority and structure, which the book marks as not applicable, and nothing records who the rival governments are.

After this work, such a world has 2–4 **factions**, each divided into one or more **nations**.

- A **faction** is a bloc with one government, law level and, where the rules call for it, culture. Every pair of factions has a relationship, from alliance to total war.
- A **nation** belongs to a faction and shares its government, law and culture. It has its own population, tech levels, cities and wealth.
- One nation hosts the starport. The world's UWP law and tech levels are that nation's.

The generator makes all the dice rolls. Rails stores, displays and edits the results.

## 1. What the book says

| Topic | Rule | Page |
|---|---|---|
| Faction count | D3+1 | 156, 160 |
| Nations in a faction | 1D. On a 5, may multiply by (10 − PCR). On a 6, also multiply by (Population code − D3), minimum 2. Large counts are "flavour" | 156 |
| Nation population | No fixed procedure; use the major city method | 155, 157 |
| Nation capitals | Each nation may have a capital city, code `Cn` | 155 |
| Government, law and culture of nations | All members of a faction may share one set, or each nation may be rolled separately. The worked example shares them | 156, 162 |
| Faction government | 2D−7 + the *world's* Population code, whatever the faction's size | 156 |
| Faction population | No fixed procedure; use the major city method | 155, 157 |
| Centralisation | DM+1 for Government 7 *and* the DM for the faction's own government | 158 |
| Relationships | 1D per pair, DM−1 if both have the same Government code; result 0 (alliance) to 9 (total war) | 160–161 |
| Law level | 2D−7 + government, per faction. The UWP value belongs to the government at or nearest the starport | 163, 171, 251 |
| High common TL, every nation except the starport host | World high − 2 + TLM + DMs, held between world low and world high. Government 5: +2. Government 0, 6, D, E: −2 | 175–176 |
| Low common TL, every nation except the starport host | World low + DMs, held between world low and the nation's high. As above, plus PCR 7+: +1 | 176 |
| Military TLs | The Government 7 DM+2 applies to every nation | 178–179 |
| Culture | World diversity gets DM+4. On 12+, factions may have separate cultures, each re-rolling diversity without the +4. A single recorded culture is the starport host's | 181 |
| Economy | Optional: GWP per capita, inequality and development score per faction or nation, combined as population-weighted averages. Trade codes, starport, RU factors and WTN stay world-wide | 189–192 |
| Profiles | Faction `I-G-S`, relationship `I+II=#`, nation `I.I`. Strength `G` marks an official government | 161–162, 213 |
| City codes | `Cf` faction capital, `Cn` national capital | 155 |

Already implemented for Government 7: the PCR DM−2 (p. 151), diversity DM+4, low common TL DM−2, the military TL DMs and the neutral GWP modifier.

## 2. Decisions

The book leaves these to the Referee. All six are settled.

| # | Question | Decision |
|---|---|---|
| 1 | What if a faction rolls Government 7? The book says it spawns D3+1 more factions | **Re-roll until it is not 7**, with no limit on attempts. A faction needs one government to have a law level, and its nations already cover internal division |
| 2 | Generate nations? | **Yes, every one**, using the book's count, population, tech level and economy rules. See below |
| 3 | Which faction hosts the starport? | **Weighted random:** population share × the chance of that government rolling the world's law level. The host nation is the largest in that faction, as in the worked example (p. 171) |
| 4 | Use the optional economy rules? | **Yes.** World GWP per capita, inequality and development score become weighted averages, so these figures will change for newly generated Government 7 worlds |
| 5 | Which Population code do the DMs use? Page 179 says the nation's own, but its worked example uses the world's | **World code** for government and tech level, **the faction's own code** for culture, matching both worked examples |
| 6 | Do `governmentTypes` and `allowCaptiveGovernment` apply to factions? | **Only `allowCaptiveGovernment`.** Otherwise `governmentTypes: ["7"]` would leave factions no valid government |

### How the nation rules are applied

| Property | Level | Reason |
|---|---|---|
| Government, centralisation, authority, structure, law, culture | Faction, shared by its nations | p. 156 option, used in the worked example |
| Relationships | Faction pairs only | Nation pairs grow too fast: 200 nations would need 19,900. The worked example also stops at factions |
| Population, capital, high and low common TL, GWP | Nation | Population and TL rules are written for nations |
| Full TL subcategories | Largest nation in each faction | The worked example details only these two. Other nations get high and low TL only |
| Inequality | Faction | None of its inputs differ between nations of a faction |
| Development score | Nation | Own GWP, faction inequality |

**Counts can be large, so the multipliers are campaign options, both off by default.** Without them a faction has 1–6 nations. At PCR 3 and Population 7, a multiplied 5 gives 35 nations and a multiplied 6 gives 168–252; the 6 uses both factors, whether or not the option for a 5 is on. Rails sends the campaign's choices as the headers `x-nation-multiplier-five` and `x-nation-multiplier-six` (`true` or `false`) on every generator request, and a missing header means off. The only added limit is that a faction cannot have more nations than people. The optional "variance factors" are not used.

## 3. Generator: fix existing rule errors first

**Status: done 2026-12-19, generator commit `05923e0`.** Covered by `test/testLawDetails.js` and `test/testTechLevelSubcategoryDMs.js`. The Problem and Evidence columns describe the code before the fix.

Factions reuse the law and tech level functions, so these errors would be repeated for every faction. They affect **all** populated worlds, so ship them as a separate change. Rows with figures were confirmed by running the code (5,000–20,000 worlds each); the rest come from reading it.

| Function | Problem | Evidence |
|---|---|---|
| `systemOfJustice` | Governments 8–C and F get +4; the book says −2. The −2 for a judicial authority is missing (p. 164) | Government B is "traditional" 83% of the time; should be 8% |
| `uniformityOfLaw` | Ignores centralisation. Confederal is always territorial; federal is territorial on 1–5 and personal on 6 (p. 164) | Confederal worlds are territorial 17% of the time; should be 100% |
| `presumptionOfInnocence` | Adversarial gets −2 instead of +2 (p. 165) | At law level 6: 42%; should be 92% |
| `deathPenalty` | The +4 tests government 9+ instead of law level 9+ (p. 165) | Government 4, law level 10: 41%; should be 92% |
| All five law subcategories | Results below 0 are not raised to 0 (p. 165) | Government 4, law level 0: 85% of worlds have a negative value |
| `weaponsAndArmour` | Reads `population.concentration`, which does not exist, so the PCR DMs never apply; also tests above 8 rather than 8+ | Code reading |
| `manufacturing` | Population 8+ gets −1 instead of +1 (p. 177) | Code reading |
| `personalMilitary` | Law level 7 gets +2 (should be 0), D+ gets +1 (should be +2), and an `\|\|` makes the last test always true (p. 178) | Code reading |
| `lowCommonTechLevel` | Half of an odd TL is not rounded down (p. 175) | TL9 worlds can come out at 4.5 |

## 4. Generator: balkanisation

**Status: done 2026-12-19, generator commit `11b01a2`.** Covered by `test/testBalkanisation.js`.

### 4.1 New classes, in `balkanisation/`

| Class | Responsibility |
|---|---|
| `Faction`, `Nation` | Plain result objects |
| `FactionGenerator` | Count, governments, law levels, starport host |
| `NationGenerator` | Nation count and common tech levels |
| `PopulationShareAllocator` | Splits the world among factions, then each faction among its nations, and gives each major city to a nation |
| `FactionRelationshipGenerator` | One roll per pair |
| `FactionWorldView` | Presents a faction or nation to the existing rule functions as if it were a planet |
| `BalkanisationGenerator` | Runs the stages in order; the only writer of `planet.balkanisation` |

**`FactionWorldView`** is what avoids rewriting the rules. It is created with `Object.create(planet)`, then given its own `government`, `lawLevel`, `techLevel`, `population` and `buildLog`. Everything else, such as size, atmosphere and starport, is read from the planet. Trade code tests must see the world's Population code; only the culture view uses the faction's own. Views are never serialised.

**`PopulationShareAllocator`** should not call `allocateMajorCityPopulations`. That function writes to the planet, has special cases for PCR 0 and 9 that make no sense here, and can lose the rounding remainder.

- **Up to 33 shares:** the p. 153 percentage methods, at least 1% each.
- **More than 33:** the book's method needs at least two whole-percent chunks per share and no longer fits, so weight each nation by a 1D roll, with at least one person each.
- **Totals:** nations add up exactly to their faction, and factions to the census.
- **Order:** nations are numbered largest first, so `I.I` is always the largest in faction I.
- **Cities:** weighted by nation population, without exceeding it where possible. If no nation is big enough, use the one with the most population left. Many nations will have no major city.

### 4.2 Order of work in `applyPopulationDetails`

The current order doesn't suit factions: the economy runs before law details and common tech levels, but a faction's economy needs both its law and tech codes.

1. Census, PCR, urbanisation, major cities (unchanged)
2. **New, Government 7 only:** factions, governments, nations, populations, cities, starport host, law codes, each nation's high and low common TLs, relationships. A faction's TL is that of its largest nation
3. Culture: roll world diversity. On 12+, roll a culture per faction and copy the host's to the world. Otherwise all factions share the world's
4. Government details: per faction. The world's own centralisation, authority and structure become `null`
5. Economy: as now, then GWP per nation and inequality per faction, then weighted averages for factions and the world. RU, WTN and tariffs stay world-wide
6. Starport capacity (unchanged)
7. Law details per faction and tech subcategories for each faction's largest nation, with the host's copied to the world

Supporting changes:

- `TechLevelGenerator`: move the low common TL into its own step, and let `computeTechLevelDetails` accept given high and low values.
- `assignCentralisation`, `personalMilitary`, `heavyMilitary`: add the Government 7 DM when called for a faction, on top of the faction's own.
- Pass `allowCaptiveGovernment` through to `applyPopulationDetails`. It isn't available there today.
- Pinned `economics` and `culture` values still win at world level. Pinned culture applies to the host.
- Government 7 with population 0 gets no factions.

### 4.3 Response

A new top-level key on the world. It is `null` unless the world is populated and has Government 7. Nothing existing is renamed, so current Rails code ignores it.

```jsonc
"balkanisation": {
  "worldDiversity": 12,           // before the host's value replaced it
  "starportNation": "II.I",
  "factions": [{
    "designation": "I",
    "strength": "G",
    "population": 9720000,
    "populationShare": 0.54,
    "government": { "code": 11, "centralisation": "U", "authority": "E", "structure": {} },
    "lawLevel":  { "code": 10 },    // plus the usual details
    "techLevel": { "code": 7, "highCommonTechLevel": 7, "lowCommonTechLevel": 6 }, // largest nation's
    "culture":   { "diversity": 7 },
    "economics": { "perCapitaGWP": 4586.4, "totalGWP": 44579808000, "inequalityRating": 64, "developmentScore": 1.65 },
    "nations": [{                   // kept small: there may be hundreds
      "designation": "I.I",
      "population": 4474000,
      "majorCityIndexes": [0],      // positions in population.majorCityPopulations, largest first
      "highCommonTechLevel": 7,
      "lowCommonTechLevel": 6,
      "perCapitaGWP": 4586.4,
      "developmentScore": 2.12
    }]
  }],
  "relationships": [{ "factions": ["I", "II"], "code": 6 }]
}
```

### 4.4 Routes

| Route | Change |
|---|---|
| `/subsector`, `/star_system`, `/uwp`, `/social_characteristics` | Return `balkanisation` through the shared pass |
| `POST /factions` | **New.** Takes a populated Government 7 planet and returns only `balkanisation`, leaving the planet unchanged. This lets Rails add factions and nations to existing worlds. `400` for any other government, no population, or missing PCR, law level, tech level or census |
| `/culture` | For Government 7, do not write world government details. If factions are posted, re-roll their cultures |

Update `CLAUDE.md` (pipeline, routes, a Balkanisation section) and `README.md` (decisions 1, 3 and 5 as readings of the book).

### 4.5 Tests

Use Zed Prime as the main fixture, since the book works it through:

- With every nation at its faction's TL: faction I (Government B, TL7): GWP per capita Cr4,586.4. Faction II (Government 3, TL8): Cr5,990.4. World average about Cr5,232. The book prints Cr5,896.8 for faction I because its example uses 0.9 for Government B, where its own table (p. 189) says 0.7. The code follows the table
- Inequality 64 and 51, giving 58. Faction II development score 2.94
- The book has two misprints to avoid copying: p. 192 shows 0.6804 in faction II's formula (the result uses 0.6912), and the p. 213 form shows total GWP as 170,000 (should be 107,000)

Also cover: 2–4 factions and never Government 7, including several 7s in a row; nation counts for each 1D result, including the minimum multiplier of 2 and the one-person limit; shares adding up at both levels for 1, 4, 34 and 486 nations; every city assigned once; exactly one host nation, the largest in its faction, whose law and tech codes match the UWP; n(n−1)/2 relationships within 0–9; other nations' TLs within the world's low–high range; a diversity of 11 versus 12; and other governments returning `null`.

## 5. Rails

**Status: done 2026-12-19, except the release note.**

### 5.1 Storage

Use tables, with factions and nations in the same one, not another key in `stellar_objects.data`. Cities and relationships need to point at factions, and referees will name and edit them. Storing them under `data['government']` would also lose them: `Governance#to_h` drops unknown keys whenever `government_code=` is called.

**`factions`** (a nation is a row with a parent)

| Column | Notes |
|---|---|
| `stellar_object_id` | `ON DELETE CASCADE` |
| `parent_id` | Nullable, self-referencing, cascade. Empty for a faction, set for a nation |
| `name`, `position` | The designation (`I`, `II`, `II.I`) is derived with `RomanNumeral` |
| `strength`, `population` (bigint) | Strength is for factions only. The nation count is counted, not stored |
| `starport_host` | Boolean, set on a nation; partial unique index allows one per world |
| `data` | `jsonb`. Factions: `government`, `law_level`, `tech_level`, `culture`, `economics`. Nations: `tech_level`, `economics` |
| `player_notes`, `referee_notes` | Markdown |

**`faction_relationships`**: `faction_a_id`, `faction_b_id` (both cascade), `code` (0–9), `notes`. Unique index on the pair, lower id first.

**`cities.faction_id`**: nullable, `ON DELETE SET NULL`. Points at a nation.

Cascades must be in the database, because `ClearableParsecs#clear` and `StarSystemImporter#reimport!` use `delete_all`, which skips callbacks.

### 5.2 Models

- `Faction`: belongs to `stellar_object` with `touch: true`, which keeps `StarSystemDetailVersion` correct. It can reuse the `GovernanceAccessors`, `LegalSystemAccessors` and `TechLevelAccessors` modules from `HasUwp`, which only need a `data` column. Methods: `designation`, `profile`, `population_share`, `nation?`, `nations`. A nation reads government, law and culture from its faction.
- `FactionRelationship`: labels for the ten codes, `profile` (`I+II=6`), touches its faction.
- `HasUwp`: `has_many :factions`, plus `balkanised?`, `blocs` (no parent), `nations` and `starport_nation`.
- **Host values:** the host nation's tech levels and its faction's law are read from the world, not stored twice, so editing the world cannot leave them disagreeing. Changing the host runs in one transaction. The old host keeps a copy of the world's tech levels. If the new host is in another faction, the old faction keeps a copy of the world's law and the world takes the new faction's. The world's tech level stays, since the host always has the world's high TL. A change of faction changes the UWP, so ask for confirmation.
- Changing the government away from 7 keeps the factions but hides them.
- The government, law and tech level fields shared by worlds and factions moved from `HasUwp` to a new concern, `HasSocialFields`, so a faction reuses the world's tabs and edit sections.

### 5.3 Import

A new `app/domain/faction_importer.rb` replaces a world's factions and nations from a `balkanisation` payload.

- Insert factions, then nations, in bulk (`insert_all!`), since one world can have hundreds.
- Name nations with `WordGenerator` in the world's language, as cities are. Leave factions unnamed for the referee.
- Give each nation's largest city the `Cn` designation.

Four paths need it:

| Path | Note |
|---|---|
| `StarSystemImporter#import_star` | Run after `assign_cities`; have the city insert return ids so `majorCityIndexes` can be matched |
| `GeneratorMappings#assign_moons` | Moons are bulk-inserted and can be main worlds |
| `StellarObjectsController#regenerate_characteristics` | Does not rebuild cities today, so leave them unassigned here |
| `SocialCharacteristicsAssigner#update_social_fields` | Also does not rebuild cities |

The last two discard the referee's faction and nation names and notes, so say so in their confirmation prompts.

Add `GeneratorService#generate_factions`, calling `POST /factions`.

### 5.4 Screens

- **Government tab** (`_government_tab.html.erb`), when balkanised: a *Factions* section with a table (designation, name, government, law, TL, nations, population, share, starport host), then a *Relationships* section. Both use the app's collapsible table card, which has room for the *Add* button. Hide the Structure and Characteristics sections when empty, as they already do.
- **Faction rows**: the whole row opens the faction. The edit and delete buttons keep their own actions.
- **Faction page**: laid out like a world, with Overview, Pop, Gov, Law and Tech tabs that carry the faction's codes. Pop holds headcount, share, culture and major cities; the concentration rating shown is the world's, because the book has none for a faction, and urbanisation is left out. Below the tabs is a paginated table of its nations (name, population, high and low TL, capital, GWP per capita, starport host).
- **No factions yet**: a *Generate factions* button. This covers existing worlds, Traveller Map imports and worlds changed to Government 7 by hand. There is no automatic backfill. Generating clears the world's own government structure and authority, which belong to the factions. A world without a census population or concentration rating gets a message naming what is missing.
- **Law and Tech tabs**: a line such as "Applies to Zenobia (II.I), which hosts the starport".
- **Cities table and form**: a nation column, and a select grouped by faction. With hundreds of nations it needs a searchable select.
- **Editing**: `FactionsController` (factions and nations) and `FactionRelationshipsController` using the same modal and Turbo Stream approach as cities, with errors under each field.

### 5.5 Other outputs

| Output | Change |
|---|---|
| Markdown export | Factions, relationships and each faction's 10 largest nations, with a total, in `markdown_presenter_base.rb#government_section` |
| API | `_uwp_details.json.jbuilder`, following the existing government block. Each faction carries its population, culture, government, law and tech level in the layout a world has, descriptions included, plus `nation_count`, its 10 largest nations and its 10 largest cities, so the star map response stays small. Referee notes only for referees |
| OpenAPI | `openapi/components/schemas/stellar_objects.yml` |
| Elm | `StellarObject.elm` (optional field, so older responses still decode), `Factions.elm`, `AnalysisDetail.elm`. The Gov tab lists the factions in a short table; choosing one shows its Pop, Gov, Law, Tech and Notes tabs in the same panel, with a World tab to go back; correct "Balkanization" to "Balkanisation" in `Government.elm` |
| Help | Show and edit pages for terrestrial planets, planetoids, moons and belts |
| World survey form | None. It already leaves the government breakdown out of player handouts |
| Build configuration | None, so `build_config_schema.rb` and its help are untouched |

### 5.6 Tests

Faction and relationship models (designations for factions and nations, one host, pair ordering, host change within and between factions); the importer on each of the four paths, including a moon, a world with hundreds of nations and a payload without `balkanisation`; deleting through `clear` and `reimport!`; both controllers; API visibility of referee notes; Markdown; and Elm decoding with and without factions.

## 6. Delivery

| Step | Repository | Contents | Depends on |
|---|---|---|---|
| 1 | Generator | Rule fixes (section 3) | – |
| 2 | Generator | Factions, nations and `POST /factions` (section 4) | 1 |
| 3 | Rails | Tables, models, import | Response format agreed |
| 4 | Rails | Screens, editing, *Generate factions* | 2, 3 |
| 5 | Rails | Markdown, API, Elm, help, release note | 3 |

Steps 2 and 3 can ship in either order: Rails ignores the new key until it can read it, and must accept its absence. Step 4 needs step 2 deployed.

## 7. Left out of this version

- **Factions within a government**, including on unified worlds (p. 160). `parent_id` and `strength` leave room for them
- **Separately rolled governments, laws and cultures for each nation** (p. 156–157). The book allows this for extra variety
- **Relationships between individual nations**
- **Secondary worlds belonging to a faction or nation** (p. 162)
- **Military branches and budgets per faction or nation** (pp. 201–204). The generator has no military rules yet
- **Factions and nations in build configuration**, so exporting and re-importing a system re-rolls them
