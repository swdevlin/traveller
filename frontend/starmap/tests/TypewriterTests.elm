module TypewriterTests exposing (typewriterTests)

import Expect
import Test exposing (Test, describe, test)
import Traveller.Typewriter as Typewriter


fields : List ( String, String )
fields =
    -- weights: "abcd" = 2, "xyz" = 1
    [ ( "first", "abcd" )
    , ( "second", "xyz" )
    , ( "third", "hello" )
    ]


typewriterTests : Test
typewriterTests =
    describe "Typewriter.reveal"
        [ test "the first field starts typing at once" <|
            \_ ->
                Typewriter.reveal 3 fields "first"
                    |> Expect.equal "abc"
        , test "a later field waits for the weight of the fields before it" <|
            \_ ->
                Typewriter.reveal 4 fields "third"
                    |> Expect.equal "h"
        , test "a field not yet started is empty" <|
            \_ ->
                Typewriter.reveal 2 fields "third"
                    |> Expect.equal ""
        , test "an unknown key is empty" <|
            \_ ->
                Typewriter.reveal 100 fields "fourth"
                    |> Expect.equal ""
        , test "negative time hides everything" <|
            \_ ->
                Typewriter.reveal -1 fields "first"
                    |> Expect.equal ""
        , test "inserting a field only delays the fields after it" <|
            \_ ->
                let
                    withNew =
                        [ ( "first", "abcd" ), ( "new", "abcdefghi" ), ( "second", "xyz" ), ( "third", "hello" ) ]
                in
                ( Typewriter.reveal 3 withNew "first", Typewriter.reveal 3 withNew "second" )
                    |> Expect.equal ( "abc", "" )
        ]
