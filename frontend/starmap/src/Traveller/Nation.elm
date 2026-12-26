module Traveller.Nation exposing (Nation, NationsPage, nationsPageDecoder)

{-| The nations of one faction of a balkanised world, a page at a time, as the starmap's faction Nations tab lists them.
-}

import Json.Decode as JsDecode


type alias Nation =
    { displayName : String
    , population : Int
    , techLevel : Maybe Int
    , capital : Maybe String
    , perCapitaGwp : Maybe Float
    , hostsStarport : Bool
    }


decodeNation : JsDecode.Decoder Nation
decodeNation =
    JsDecode.map6 Nation
        (JsDecode.field "display_name" JsDecode.string)
        (JsDecode.field "population" JsDecode.int)
        (JsDecode.maybe (JsDecode.field "tech_level" JsDecode.int))
        (JsDecode.maybe (JsDecode.field "capital" JsDecode.string))
        (JsDecode.maybe (JsDecode.field "per_capita_gwp" JsDecode.float))
        (JsDecode.field "hosts_starport" JsDecode.bool)


type alias NationsPage =
    { nations : List Nation
    , count : Int
    , page : Int
    , pages : Int
    }


nationsPageDecoder : JsDecode.Decoder NationsPage
nationsPageDecoder =
    JsDecode.map4 NationsPage
        (JsDecode.field "nations" (JsDecode.list decodeNation))
        (JsDecode.field "count" JsDecode.int)
        (JsDecode.field "page" JsDecode.int)
        (JsDecode.field "pages" JsDecode.int)
