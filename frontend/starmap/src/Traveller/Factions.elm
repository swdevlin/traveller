module Traveller.Factions exposing (Faction, describe, describeRelationship, nationsTab, selected, tabId)

{-| The factions of a balkanised world as the star map's panel shows them. Each is described with the same fields as
the world itself, so the world's Gov, Law and Tech tabs can show a faction too.
-}

import FormatNumber exposing (format)
import FormatNumber.Locales exposing (Decimals(..), usLocale)
import List.Extra
import Parser exposing (Parser)
import Traveller.LawLevel as LawLevel
import Traveller.Population exposing (CultureTrait)
import Traveller.Records exposing (Records)
import Traveller.StellarObject exposing (FactionData, FactionRelationshipData)
import Traveller.TechLevel as TechLevel


type alias Faction =
    { designation : String
    , heading : String
    , hostsStarport : Bool

    -- one character each, for the list of factions and the tabs
    , codes : { population : String, government : String, lawLevel : String, techLevel : String }
    , profile : String
    , governmentType : String
    , nationCount : String
    , populationCount : String
    , share : String
    , populationRows : List ( String, String )
    , cities : List ( String, String )
    , cultureTrait : List CultureTrait
    , records : Records
    , noGovernment : Bool
    , noLawLevel : Bool
    , noTechLevel : Bool
    , social : { government : String, lawLevel : String, techLevel : String }
    , government :
        { description : String
        , judicial : String
        , executive : String
        , legislative : String
        , authority : String
        , centralisation : String
        }
    , lawSubClassifications :
        { weaponsAndArmour : String
        , criminalLaw : String
        , economicLaw : String
        , privateLaw : String
        , personalRights : String
        }
    , lawCharacteristics :
        { uniformity : String
        , judicialSystem : String
        , deathPenalty : String
        , presumedInnocence : String
        , econometricInfractionsAdministrative : String
        }
    , techDetail :
        { descriptor : String
        , energy : String
        , electronics : String
        , manufacturing : String
        , medical : String
        , environmental : String
        , land : String
        , sea : String
        , air : String
        , space : String
        , personalMilitary : String
        , heavyMilitary : String
        }
    }


{-| `worldConcentration` is the world's: the book has none for a faction.
-}
describe : Maybe Int -> FactionData -> Faction
describe worldConcentration faction =
    let
        structure field =
            faction.government.structure |> Maybe.andThen field |> codeAndDescription identity

        characteristic field =
            faction.government.characteristics |> Maybe.andThen field |> codeAndDescription identity

        law field =
            faction.lawLevel.subClassifications |> Maybe.andThen field |> codeAndDescription hexDigit

        lawCharacteristic field =
            faction.lawLevel.characteristics |> Maybe.andThen field

        tech field =
            field faction.techLevel |> codeAndDescription hexDigit

        governmentType =
            Maybe.withDefault "" faction.government.type_

        population =
            faction.population
    in
    { designation = faction.designation
    , heading = faction.displayName
    , hostsStarport = faction.hostsStarport
    , codes =
        { population = hexDigit population.code
        , government = code faction.governmentCode
        , lawLevel = code faction.lawLevelCode
        , techLevel = code faction.techLevelCode
        }
    , profile = faction.profile
    , governmentType = governmentType
    , nationCount = count faction.nationCount
    , populationCount = count population.count
    , share = Maybe.map (percentage population.count) population.share |> Maybe.withDefault "—"
    , populationRows =
        List.filter (\( _, value ) -> value /= "")
            [ ( "Profile", faction.profile )
            , ( "Strength", Maybe.withDefault "" faction.strength )
            , ( "Population", hexDigit population.code ++ " – " ++ count population.count )
            , ( "Share of World", Maybe.map (percentage population.count) population.share |> Maybe.withDefault "" )
            , ( "Concentration (World)", Maybe.map String.fromInt worldConcentration |> Maybe.withDefault "" )
            , ( "Major Cities", String.fromInt population.majorCities )
            , ( "Major City Population", count population.majorCityPopulation )
            , ( "Starport"
              , if faction.hostsStarport then
                    "Hosts the starport"

                else
                    ""
              )
            ]
    , cities = List.map (\city -> ( city.name ++ " (" ++ city.nation ++ ")", count city.population )) population.cities
    , cultureTrait = faction.cultureTrait
    , records = faction.records
    , noGovernment = False
    , noLawLevel = False
    , noTechLevel = False
    , social =
        { government = join (code faction.governmentCode) governmentType
        , lawLevel = withDescription LawLevel.parser LawLevel.description faction.lawLevelCode
        , techLevel = withDescription TechLevel.parser TechLevel.description faction.techLevelCode
        }
    , government =
        { description = Maybe.withDefault "" faction.government.description
        , judicial = structure .judicial
        , executive = structure .executive
        , legislative = structure .legislative
        , authority = characteristic .authority
        , centralisation = characteristic .centralisation
        }
    , lawSubClassifications =
        { weaponsAndArmour = law .weaponsAndArmour
        , criminalLaw = law .criminalLaw
        , economicLaw = law .economicLaw
        , privateLaw = law .privateLaw
        , personalRights = law .personalRights
        }
    , lawCharacteristics =
        { uniformity = lawCharacteristic .uniformity |> codeAndDescription identity
        , judicialSystem = lawCharacteristic .judicialSystem |> codeAndDescription identity
        , deathPenalty = lawCharacteristic .deathPenalty |> yesOrNo
        , presumedInnocence = lawCharacteristic .presumedInnocence |> yesOrNo
        , econometricInfractionsAdministrative = lawCharacteristic .econometricInfractionsAdministrative |> yesOrNo
        }
    , techDetail =
        { descriptor = techDescriptor faction
        , energy = tech .energy
        , electronics = tech .electronics
        , manufacturing = tech .manufacturing
        , medical = tech .medical
        , environmental = tech .environmental
        , land = tech .land
        , sea = tech .sea
        , air = tech .air
        , space = tech .space
        , personalMilitary = tech .personalMilitary
        , heavyMilitary = tech .heavyMilitary
        }
    }


describeRelationship : FactionRelationshipData -> ( String, String )
describeRelationship relationship =
    ( relationship.profile, relationship.label ++ " – " ++ relationship.description )


{-| The panel keeps its open tab as a string. A faction's tabs are the world's with the faction in front, such as
"faction:II:law".
-}
tabId : Faction -> String -> String
tabId faction section =
    String.join ":" [ "faction", faction.designation, section ]


{-| The faction a tab belongs to and which of its tabs it is, or Nothing for a tab of the world's own.
-}
selected : String -> List Faction -> Maybe ( Faction, String )
selected tab factions =
    case String.split ":" tab of
        [ "faction", designation, section ] ->
            List.Extra.find (\faction -> faction.designation == designation) factions
                |> Maybe.map (\faction -> ( faction, section ))

        _ ->
            Nothing


{-| The designation of the faction whose Nations tab this is, such as "II" for "faction:II:nations".
-}
nationsTab : String -> Maybe String
nationsTab tab =
    case String.split ":" tab of
        [ "faction", designation, "nations" ] ->
            Just designation

        _ ->
            Nothing


techDescriptor : FactionData -> String
techDescriptor faction =
    let
        lowest =
            Maybe.map (\low -> "Lowest common tech level " ++ hexDigit low) faction.lowCommonTechLevel
    in
    List.filterMap identity [ faction.techLevel.descriptor, lowest ]
        |> String.join ". "


codeAndDescription : (code -> String) -> Maybe { item | code : code, description : String } -> String
codeAndDescription toText item =
    case item of
        Just value ->
            join (toText value.code) value.description

        Nothing ->
            ""


withDescription : Parser level -> (level -> String) -> Maybe Int -> String
withDescription parser describer maybeCode =
    let
        digit =
            code maybeCode
    in
    Parser.run parser digit |> Result.map describer |> Result.withDefault "" |> join digit


join : String -> String -> String
join digit description =
    if description == "" then
        digit

    else
        digit ++ " – " ++ description


yesOrNo : Maybe Bool -> String
yesOrNo value =
    case value of
        Just True ->
            "Yes"

        Just False ->
            "No"

        Nothing ->
            ""


count : Int -> String
count value =
    format { usLocale | decimals = Exact 0, thousandSeparator = " " } (toFloat value)


percentage : Int -> Float -> String
percentage people share =
    if people > 0 && share < 0.001 then
        "under 0.1%"

    else
        format { usLocale | decimals = Exact 1 } (share * 100) ++ "%"


code : Maybe Int -> String
code value =
    Maybe.map hexDigit value |> Maybe.withDefault "—"


hexDigit : Int -> String
hexDigit value =
    String.slice value (value + 1) "0123456789ABCDEFGHJKLMNPQRSTUVWXYZ"
