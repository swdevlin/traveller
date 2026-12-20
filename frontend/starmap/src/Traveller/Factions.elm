module Traveller.Factions exposing (Faction, describe, describeRelationship, fields, key)

{-| The factions of a balkanised world, as the Government panel shows them: a heading and rows of text for each.
-}

import FormatNumber exposing (format)
import FormatNumber.Locales exposing (Decimals(..), usLocale)
import Traveller.StellarObject exposing (FactionData, FactionRelationshipData)


type alias Faction =
    { heading : String
    , rows : List ( String, String )
    }


describe : FactionData -> Faction
describe faction =
    { heading = faction.displayName
    , rows =
        List.filter (\( _, value ) -> value /= "")
            [ ( "Profile", faction.profile )
            , ( "Government", Maybe.withDefault "" faction.government.type_ )
            , ( "Law Level", code faction.lawLevel )
            , ( "Tech Level", code faction.techLevel )
            , ( "Population", format { usLocale | decimals = Exact 0, thousandSeparator = " " } (toFloat faction.population) ++ share faction.populationShare )
            , ( "Starport"
              , if faction.hostsStarport then
                    "Hosts the starport"

                else
                    ""
              )
            , ( "Nations", nations faction )
            ]
    }


describeRelationship : FactionRelationshipData -> ( String, String )
describeRelationship relationship =
    ( relationship.profile, relationship.label ++ " – " ++ relationship.description )


{-| The rows under keys of their own, for the typewriter effect.
-}
fields : Faction -> List ( String, String )
fields faction =
    List.map (\( label, value ) -> ( key faction label, value )) faction.rows


{-| The profile starts with the designation, so it tells apart two factions of the same name.
-}
key : Faction -> String -> String
key faction label =
    String.join "-" [ "faction", faction.heading, faction.rows |> List.head |> Maybe.map Tuple.second |> Maybe.withDefault "", label ]


share : Maybe Float -> String
share maybeShare =
    case maybeShare of
        Just value ->
            " (" ++ String.fromInt (round (value * 100)) ++ "%)"

        Nothing ->
            ""


code : Maybe { code : Maybe Int } -> String
code level =
    level |> Maybe.andThen .code |> Maybe.map hexDigit |> Maybe.withDefault ""


hexDigit : Int -> String
hexDigit value =
    String.slice value (value + 1) "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ"


nations : FactionData -> String
nations faction =
    let
        listed =
            List.map nationName faction.nations

        more =
            faction.nationCount - List.length faction.nations
    in
    if List.isEmpty listed then
        ""

    else if more > 0 then
        String.join ", " listed ++ " and " ++ String.fromInt more ++ " more"

    else
        String.join ", " listed


nationName : { nation | designation : String, name : Maybe String } -> String
nationName nation =
    case nation.name of
        Just name ->
            name ++ " (" ++ nation.designation ++ ")"

        Nothing ->
            nation.designation
