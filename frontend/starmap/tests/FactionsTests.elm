module FactionsTests exposing (suite)

import Expect
import Json.Decode as JsDecode
import Test exposing (Test, describe, test)
import Traveller.Factions as Factions
import Traveller.StellarObject exposing (GovernmentDetailData, decodeGovernmentDetail)


decode : String -> Result JsDecode.Error GovernmentDetailData
decode =
    JsDecode.decodeString decodeGovernmentDetail


balkanised : String
balkanised =
    """
    { "label": "Government", "code": 7, "type": "Balkanisation", "description": "No central authority",
      "starport_nation": "I.I",
      "factions": [
        { "designation": "I", "name": "The League", "display_name": "The League", "profile": "I-B-G",
          "population": 1250000, "population_share": 0.544, "government": { "code": 11, "type": "Non-Charismatic Dictatorship" },
          "law_level": { "code": 9 }, "tech_level": { "code": 12 }, "hosts_starport": true, "nation_count": 12,
          "nations": [
            { "designation": "I.I", "name": "Airmdro", "hosts_starport": true },
            { "designation": "I.II", "name": null, "hosts_starport": false } ] },
        { "designation": "II", "name": null, "display_name": "Faction II", "profile": "II-0-G",
          "population": 900, "population_share": null, "government": { "code": null, "type": null },
          "law_level": null, "tech_level": null, "hosts_starport": false, "nation_count": 0, "nations": [] } ],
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
        , test "describes each faction, leaving out what is not known" <|
            \_ ->
                decode balkanised
                    |> Result.map (.factions >> Maybe.withDefault [] >> List.map Factions.describe)
                    |> Expect.equal
                        (Ok
                            [ { heading = "The League"
                              , rows =
                                    [ ( "Profile", "I-B-G" )
                                    , ( "Government", "Non-Charismatic Dictatorship" )
                                    , ( "Law Level", "9" )
                                    , ( "Tech Level", "C" )
                                    , ( "Population", "1 250 000 (54%)" )
                                    , ( "Starport", "Hosts the starport" )
                                    , ( "Nations", "Airmdro (I.I), I.II and 10 more" )
                                    ]
                              }
                            , { heading = "Faction II", rows = [ ( "Profile", "II-0-G" ), ( "Population", "900" ) ] }
                            ]
                        )
        , test "describes relationships" <|
            \_ ->
                decode balkanised
                    |> Result.map (.relationships >> Maybe.withDefault [] >> List.map Factions.describeRelationship)
                    |> Expect.equal (Ok [ ( "I+II=8", "War – Ongoing conventional warfare" ) ])
        ]
