module Traveller.HostView exposing (HostView, findStar, fromObject, objectId, travelTimes)

{-| One star or object, or the travel times in a star system, shown on its own, in a window that the site embedding the starmap opens (Foundry VTT).

`view` is "star", "object", "travel" or "reference". The last is the search of the rulebooks, and the rest does not apply to it. `ref` says which one: a star's orbit sequence, as the starmap has no id for a star,
or an object's id. Travel times are for the whole system. `x` and `y` are the hex of its star system, which says how much of it has been surveyed.

-}

import Traveller.HexAddress exposing (HexAddress)
import Traveller.StellarObject exposing (StarData, StellarObject(..), getInnerStarData)


type alias HostView =
    { view : String
    , ref : String
    , x : Int
    , y : Int
    }


fromObject : HexAddress -> StellarObject -> HostView
fromObject hex stellarObject =
    case objectId stellarObject of
        Just id ->
            { view = "object", ref = String.fromInt id, x = hex.x, y = hex.y }

        Nothing ->
            { view = "star", ref = starRef stellarObject, x = hex.x, y = hex.y }


{-| The travel times between everything in a star system.
-}
travelTimes : HexAddress -> HostView
travelTimes hex =
    { view = "travel", ref = "system", x = hex.x, y = hex.y }


{-| The id of anything but a star.
-}
objectId : StellarObject -> Maybe Int
objectId stellarObject =
    case stellarObject of
        GasGiant data ->
            Just data.id

        TerrestrialPlanet data ->
            Just data.id

        Planetoid data ->
            Just data.id

        PlanetoidBelt data ->
            Just data.id

        Star _ ->
            Nothing


starRef : StellarObject -> String
starRef stellarObject =
    case stellarObject of
        Star star ->
            (getInnerStarData star).orbitSequence

        _ ->
            ""


{-| The star with an orbit sequence, among a star, its companion and the stars that orbit it.
-}
findStar : String -> StarData -> Maybe StarData
findStar ref star =
    let
        inner =
            getInnerStarData star

        orbitingStar stellarObject =
            case stellarObject of
                Star child ->
                    Just child

                _ ->
                    Nothing

        others =
            List.filterMap identity [ inner.companion ] ++ List.filterMap orbitingStar inner.stellarObjects
    in
    if inner.orbitSequence == ref then
        Just star

    else
        List.filterMap (findStar ref) others |> List.head
