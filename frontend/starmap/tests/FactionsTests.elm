module FactionsTests exposing (suite)

import Expect
import Json.Decode as JsDecode
import Test exposing (Test, describe, test)
import Traveller.Factions as Factions exposing (Faction)
import Traveller.StellarObject exposing (GovernmentDetailData, decodeGovernmentDetail)


decode : String -> Result JsDecode.Error GovernmentDetailData
decode =
    JsDecode.decodeString decodeGovernmentDetail


factions : Result JsDecode.Error (List Faction)
factions =
    decode balkanised
        |> Result.map (.factions >> Maybe.withDefault [] >> List.map (Factions.describe (Just 6)))


balkanised : String
balkanised =
    """
    { "label": "Government", "code": 7, "type": "Balkanisation", "description": "No central authority",
      "starport_nation": "I.I",
      "factions": [
        { "designation": "I", "name": "The League", "display_name": "The League", "profile": "I-B-G",
          "strength": { "code": "G", "description": "Official government" },
          "population": { "code": 6, "range": "Millions", "count": 1250000, "share": 0.544, "major_cities": 3,
                          "major_city_population": 900000, "cities": [ { "name": "Cele", "nation": "I.I", "population": 500000 } ] },
          "culture": { "traits": [ { "label": "Diversity", "code": "D", "value": 5, "low_label": "Monolithic", "high_label": "Multicultural", "min": 1, "max": 20, "dm": 1 } ] },
          "government": { "label": "Government", "code": 11, "type": "Non-Charismatic Dictatorship", "description": "One ruler",
                          "structure": { "judicial": { "label": "Judicial", "code": "M", "description": "Multiple Councils" } },
                          "characteristics": { "authority": { "label": "Authority", "code": "E", "description": "Executive" } } },
          "law_level": { "label": "Law Level", "code": 9,
                         "sub_classifications": { "criminal_law": { "label": "Criminal Law", "code": 10, "description": "Strict" } },
                         "characteristics": { "death_penalty": { "label": "Death Penalty", "value": true } } },
          "tech_level": { "label": "Tech Level", "code": 12, "descriptor": "Stellar", "energy": { "label": "Energy", "code": 11, "description": "Fusion" } },
          "low_common_tech_level": 9, "hosts_starport": true, "survey_records_html": "<p>Open</p>",
          "nation_count": 12,
          "nations": [
            { "designation": "I.I", "name": "Airmdro", "hosts_starport": true },
            { "designation": "I.II", "name": null, "hosts_starport": false } ] },
        { "designation": "II", "name": null, "display_name": "Faction II", "profile": "II-O",
          "strength": { "code": null, "description": null },
          "population": { "code": 1, "range": null, "count": 10, "share": 0.0, "major_cities": 0, "major_city_population": 0, "cities": [] },
          "culture": { "traits": [] },
          "government": { "label": "Government", "code": null },
          "law_level": { "label": "Law Level", "code": null, "sub_classifications": { "label": "x" }, "characteristics": { "label": "x" } },
          "tech_level": { "label": "Tech Level", "code": null, "descriptor": null },
          "low_common_tech_level": null, "hosts_starport": false, "nation_count": 0, "nations": [] } ],
      "relationships": [
        { "factions": ["I", "II"], "profile": "I+II=8", "code": 8, "label": "War", "description": "Ongoing conventional warfare", "notes": null } ] }
    """


suite : Test
suite =
    describe "Factions"
        [ test "decodes a government without factions" <|
            \_ ->
                decode """{ "label": "Government", "code": 4, "type": "Representative Democracy", "description": "Elected" }"""
                    |> Result.map .factions
                    |> Expect.equal (Ok Nothing)
        , test "describes a faction's government, law and technology as a world's are" <|
            \_ ->
                factions
                    |> Result.map
                        (List.take 1
                            >> List.map
                                (\faction ->
                                    [ faction.social.government
                                    , faction.government.judicial
                                    , faction.government.authority
                                    , faction.lawSubClassifications.criminalLaw
                                    , faction.lawCharacteristics.deathPenalty
                                    , faction.techDetail.energy
                                    , faction.techDetail.descriptor
                                    ]
                                )
                        )
                    |> Expect.equal
                        (Ok
                            [ [ "B – Non-Charismatic Dictatorship"
                              , "M – Multiple Councils"
                              , "E – Executive"
                              , "A – Strict"
                              , "Yes"
                              , "B – Fusion"
                              , "Stellar. Lowest common tech level 9"
                              ]
                            ]
                        )
        , test "describes a faction's population" <|
            \_ ->
                factions
                    |> Result.map (List.take 1 >> List.map .populationRows)
                    |> Expect.equal
                        (Ok
                            [ [ ( "Profile", "I-B-G" )
                              , ( "Strength", "Official government" )
                              , ( "Population", "6 – 1 250 000" )
                              , ( "Share of World", "54.4%" )
                              , ( "Concentration (World)", "6" )
                              , ( "Major Cities", "3" )
                              , ( "Major City Population", "900 000" )
                              , ( "Starport", "Hosts the starport" )
                              ]
                            ]
                        )
        , test "shows a dash for the codes a faction lacks, and does not round a small share to nothing" <|
            \_ ->
                factions
                    |> Result.map (List.drop 1 >> List.map (\faction -> ( faction.codes, faction.share )))
                    |> Expect.equal
                        (Ok [ ( { population = "1", government = "—", lawLevel = "—", techLevel = "—" }, "under 0.1%" ) ])
        , test "a faction's tab leads back to it, and the world's tabs to none" <|
            \_ ->
                factions
                    |> Result.map
                        (\all ->
                            List.map (\tab -> Factions.selected tab all |> Maybe.map (Tuple.mapFirst .designation))
                                (List.map (\faction -> Factions.tabId faction "law") all ++ [ "gov", "faction:IX:law" ])
                        )
                    |> Expect.equal (Ok [ Just ( "I", "law" ), Just ( "II", "law" ), Nothing, Nothing ])
        , test "describes relationships" <|
            \_ ->
                decode balkanised
                    |> Result.map (.relationships >> Maybe.withDefault [] >> List.map Factions.describeRelationship)
                    |> Expect.equal (Ok [ ( "I+II=8", "War – Ongoing conventional warfare" ) ])
        ]
