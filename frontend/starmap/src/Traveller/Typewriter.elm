module Traveller.Typewriter exposing (Reveal, reveal)

{-| The typewriter effect on the analysis detail tabs.

Each tab lists its fields as `( key, text )` pairs, in the order they should
type out. A field starts typing once every field listed before it has had its
turn, so adding a field means adding one entry to the tab's list where it
belongs: there are no numbered slots to keep in step.

-}

import Dict exposing (Dict)


{-| Look up a field by key and get the portion of its text typed so far.
A key that is not in the tab's list gives "", so a mistyped key shows up as a
blank field rather than an off-by-one delay.
-}
type alias Reveal =
    String -> String


{-| Build the reveal function for one tab. `timeChars` is the number of ticks
since the tab was opened; a negative value hides everything.
-}
reveal : Int -> List ( String, String ) -> Reveal
reveal timeChars fields =
    let
        starts : Dict String ( Int, String )
        starts =
            fields
                |> List.foldl
                    (\( key, str ) ( start, acc ) ->
                        ( start + weight str
                        , if Dict.member key acc then
                            acc

                          else
                            Dict.insert key ( start, str ) acc
                        )
                    )
                    ( 0, Dict.empty )
                |> Tuple.second
    in
    \key ->
        case Dict.get key starts of
            Just ( start, str ) ->
                if timeChars < 0 then
                    ""

                else
                    String.left (timeChars - start) str

            Nothing ->
                ""


{-| How many ticks a field holds up the fields after it. Long text counts for
less than its length so a long description doesn't stall the rest of the tab.
-}
weight : String -> Int
weight str =
    floor <| sqrt <| toFloat <| String.length str
