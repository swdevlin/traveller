module HostViewTests exposing (suite)

import Codec
import Expect
import Json.Decode as JsDecode
import SummaryFixtures
import Test exposing (Test, describe, test)
import Traveller.HostView as HostView
import Traveller.StellarObject exposing (InnerStarData, StarData(..), StellarObject(..), codecStarData, decodeStellarObject, getInnerStarData)


{-| Star A with companion Ab, and B orbiting it with companion Bb.
-}
withStars : InnerStarData -> StarData
withStars inner =
    let
        star ref companion objects =
            StarDataWrap { inner | orbitSequence = ref, companion = companion, stellarObjects = objects }
    in
    star "A"
        (Just (star "Ab" Nothing []))
        (inner.stellarObjects ++ [ Star (star "B" (Just (star "Bb" Nothing [])) []) ])


find : String -> Result JsDecode.Error (Maybe String)
find ref =
    JsDecode.decodeString (Codec.decoder codecStarData) SummaryFixtures.drizzleTree
        |> Result.map (getInnerStarData >> withStars >> HostView.findStar ref >> Maybe.map (getInnerStarData >> .orbitSequence))


suite : Test
suite =
    describe "HostView"
        [ describe "findStar finds a star wherever it is in the system"
            (List.map
                (\ref -> test ref <| \_ -> find ref |> Expect.equal (Ok (Just ref)))
                [ "A", "Ab", "B", "Bb" ]
            )
        , test "findStar finds nothing for a star that is not there" <|
            \_ -> find "C" |> Expect.equal (Ok Nothing)
        , test "a star is named by its orbit sequence" <|
            \_ ->
                JsDecode.decodeString (Codec.decoder codecStarData) SummaryFixtures.drizzleTree
                    |> Result.map (Star >> HostView.fromObject { x = -3, y = 7 })
                    |> Expect.equal (Ok { view = "star", ref = "A", x = -3, y = 7 })
        , test "travel times are for the system in a hex" <|
            \_ -> HostView.travelTimes { x = -3, y = 7 } |> Expect.equal { view = "travel", ref = "system", x = -3, y = 7 }
        , test "a moon is named by its id, like any other object" <|
            \_ ->
                JsDecode.decodeString decodeStellarObject SummaryFixtures.fullMoon
                    |> Result.map (HostView.fromObject { x = 1, y = 2 })
                    |> Result.map (\hostView -> ( hostView.view, String.toInt hostView.ref /= Nothing ))
                    |> Expect.equal (Ok ( "object", True ))
        ]
