module Traveller.TravelTable exposing (Msgs, view, viewModal, viewWindow)

import Element
    exposing
        ( Element
        , column
        , el
        , fill
        , height
        , row
        , text
        , width
        )
import Element.Border as Border
import Element.Events as Events
import Element.Font as Font
import Html
import Html.Attributes as HtmlAttrs
import Html.Events
import Json.Decode
import Traveller.StarSystemDetail exposing (StarSystemDetail)
import Traveller.StarSystemMap exposing (MapNode, systemNodes)
import Traveller.StellarObject exposing (getStellarOrbit)
import Traveller.TravelCalculations exposing (calcDistance2F, transmissionTimeInSeconds, transmissionTimeText, travelTimeHoursDays, travelTimeInSeconds)
import Traveller.UI
    exposing
        ( fontVar
        , zeroEach
        )


type alias Msgs msg =
    { setMDrive : Int -> msg
    , setTransmit : Bool -> msg
    , close : msg
    , noOp : msg
    }


view : Msgs msg -> Int -> Bool -> StarSystemDetail -> Element msg
view _ mDrive transmit starSystemDetail =
    viewGrid (systemNodes True starSystemDetail) mDrive transmit


viewModal : Msgs msg -> Int -> Bool -> StarSystemDetail -> Element msg
viewModal msgs mDrive transmit starSystemDetail =
    el
        [ width fill
        , height fill
        , Events.onClick msgs.close
        ]
    <|
        column
            [ Element.centerX
            , Element.centerY
            , Element.htmlAttribute (Html.Events.stopPropagationOn "click" (Json.Decode.succeed ( msgs.noOp, True )))
            , Element.htmlAttribute (HtmlAttrs.class "starmap-glass-panel")
            , Element.padding 20
            , Border.rounded 6
            , Border.shadow { offset = ( 0, 8 ), size = 0, blur = 32, color = Element.rgba 0 0 0 0.25 }
            ]
            [ row
                [ width fill
                , Element.paddingEach { zeroEach | bottom = 12 }
                , Border.widthEach { zeroEach | bottom = 1 }
                , Element.htmlAttribute (HtmlAttrs.style "border-color" "var(--color-outline)")
                ]
                [ el [ Font.size 16, fontVar "--color-fg-bright", Font.bold ]
                    (text "Travel Times")
                , el
                    [ Element.alignRight
                    , Events.onClick msgs.close
                    , Element.htmlAttribute (HtmlAttrs.style "cursor" "pointer")
                    , Font.size 14
                    , fontVar "--color-fg-muted"
                    , Element.htmlAttribute (HtmlAttrs.class "starmap-modal-close")
                    ]
                    (text "✕")
                ]
            , column
                [ Element.paddingEach { zeroEach | top = 12 }
                , Element.spacing 12
                ]
                [ viewMDriveSelector msgs mDrive transmit
                , view msgs mDrive transmit starSystemDetail
                ]
            ]


{-| The table filling the page, for a window of the site that embeds the starmap.
-}
viewWindow : Msgs msg -> Int -> Bool -> StarSystemDetail -> Element msg
viewWindow msgs mDrive transmit starSystemDetail =
    el
        [ width fill
        , height fill
        , Element.scrollbars
        , Element.htmlAttribute (HtmlAttrs.class "host-view")
        ]
    <|
        column [ Element.padding 20, Element.spacing 12 ]
            [ viewMDriveSelector msgs mDrive transmit
            , view msgs mDrive transmit starSystemDetail
            ]


viewMDriveSelector : Msgs msg -> Int -> Bool -> Element msg
viewMDriveSelector msgs currentMDrive transmit =
    let
        driveButton n =
            let
                isActive =
                    not transmit && n == currentMDrive

                bgColour =
                    if isActive then
                        "var(--color-button-primary)"

                    else
                        "color-mix(in srgb, var(--color-outline) 12%, transparent)"

                fontColour =
                    if isActive then
                        "var(--color-fg-bright)"

                    else
                        "var(--color-fg)"
            in
            el
                [ Element.padding 4
                , Element.width (Element.px 24)
                , Element.htmlAttribute (HtmlAttrs.style "background-color" bgColour)
                , Border.rounded 3
                , Font.size 13
                , Element.htmlAttribute (HtmlAttrs.style "color" fontColour)
                , Font.center
                , Events.onClick (msgs.setMDrive n)
                , Element.htmlAttribute <| HtmlAttrs.style "cursor" "pointer"
                ]
                (text (String.fromInt n))

        transmitButton =
            el
                [ Element.paddingXY 8 4
                , Element.htmlAttribute (HtmlAttrs.style "background-color" (activeBg transmit))
                , Element.htmlAttribute (HtmlAttrs.style "color" (activeFg transmit))
                , Border.rounded 3
                , Font.size 13
                , Events.onClick (msgs.setTransmit True)
                , Element.htmlAttribute <| HtmlAttrs.style "cursor" "pointer"
                ]
                (text "Transmit")

        activeBg isActive =
            if isActive then
                "var(--color-button-primary)"

            else
                "color-mix(in srgb, var(--color-outline) 12%, transparent)"

        activeFg isActive =
            if isActive then
                "var(--color-fg-bright)"

            else
                "var(--color-fg)"
    in
    row [ Element.spacing 6, Element.centerY ]
        (el [ Font.size 13, fontVar "--color-fg-muted" ] (text "M-Drive")
            :: List.map driveButton (List.range 1 10)
            ++ [ transmitButton ]
        )


viewGrid : List MapNode -> Int -> Bool -> Element msg
viewGrid nodes mDrive transmit =
    Element.html <|
        Html.table
            [ HtmlAttrs.class "travel-table" ]
            [ Html.thead []
                [ Html.tr [] <|
                    Html.th [ HtmlAttrs.class "travel-table-corner" ] []
                        :: List.map
                            (\node ->
                                Html.th
                                    [ HtmlAttrs.class "travel-table-header" ]
                                    [ Html.text (getStellarOrbit node.stellarObject).orbitSequence ]
                            )
                            nodes
                ]
            , Html.tbody [] <|
                List.map
                    (\rowNode ->
                        let
                            rowOrbit =
                                (getStellarOrbit rowNode.stellarObject).orbitSequence
                        in
                        Html.tr [] <|
                            Html.th
                                [ HtmlAttrs.class "travel-table-row-header" ]
                                [ Html.text rowOrbit ]
                                :: List.map
                                    (\colNode ->
                                        if rowNode.stellarObject == colNode.stellarObject then
                                            Html.td [ HtmlAttrs.class "travel-table-cell travel-table-diagonal" ] [ Html.text "—" ]

                                        else
                                            let
                                                dist =
                                                    calcDistance2F
                                                        (getStellarOrbit rowNode.stellarObject).orbitPosition
                                                        (getStellarOrbit colNode.stellarObject).orbitPosition

                                                label =
                                                    if transmit then
                                                        transmissionTimeText (transmissionTimeInSeconds dist)

                                                    else
                                                        travelTimeHoursDays (travelTimeInSeconds dist mDrive)
                                            in
                                            Html.td [ HtmlAttrs.class "travel-table-cell" ] [ Html.text label ]
                                    )
                                    nodes
                    )
                    nodes
            ]
