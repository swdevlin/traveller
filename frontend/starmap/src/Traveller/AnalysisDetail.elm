module Traveller.AnalysisDetail exposing
    ( AnalyisDetailGasGiantData
    , AnalyisDetailPlanetoidBeltData
    , AnalyisDetailPlanetoidData
    , AnalyisDetailStarData
    , AnalysisDetail(..)
    , AnalysisDetailHeader
    , CitiesTabConfig
    , MoonsTabConfig
    , PlanetoidsTabConfig
    , viewGasGiantAnalysisDetail
    , viewObjectAnalysisDetail
    , viewPlanetoidAnalysisDetail
    , viewPlanetoidBeltAnalysisDetail
    )

{-| Analysis detail views for stellar objects, with UWP-driven tab navigation.
-}

import Array
import FormatNumber exposing (format)
import FormatNumber.Locales exposing (Decimals(..), usLocale)
import Html exposing (Html)
import Html.Attributes as HtmlAttrs
import Html.Events
import Http
import Json.Decode
import List.Extra
import RemoteData exposing (RemoteData(..))
import Round
import Svg
import Svg.Attributes as SA
import Traveller.City exposing (CitiesPage)
import Traveller.Records as Records exposing (Records)
import Traveller.Sophont as Sophont exposing (Sophont)
import Traveller.StarOrbitMap as StarOrbitMap
import Traveller.StarportCapacity as StarportCapacity exposing (StarportCapacity)
import Traveller.StellarObject exposing (MoonRow, MoonsPage, PlanetoidRow, PlanetoidsPage, RingData, StarData, StellarObject(..))
import Traveller.TravelCalculations as TravelCalc


type alias AnalysisDetailHeader =
    { header : String
    }


type AnalysisDetail
    = AnalyisDetailTerrestialPlanet AnalysisDetailHeader AnalyisDetailPlanetoidData
    | AnalyisDetailPlanetoid AnalysisDetailHeader AnalyisDetailPlanetoidData
    | AnalyisDetailGasGiant AnalysisDetailHeader AnalyisDetailGasGiantData
    | AnalyisDetailPlanetoidBelt AnalysisDetailHeader AnalyisDetailPlanetoidBeltData
    | AnalyisDetailStar AnalysisDetailHeader AnalyisDetailStarData


type alias AnalyisDetailStarData =
    { spectralType : String
    , subtype : String
    , class_ : String
    , temperature : String
    , age : String
    , mass : String
    , diameter : String
    , luminosity : String
    , minimumOrbit : String
    , hzco : String
    , jumpShadow : String
    , showNames : Bool
    , primaryStarData : StarData
    , children : List StarOrbitMap.ChildNode
    }


type alias MoonsTabConfig msg =
    { page : RemoteData Http.Error MoonsPage
    , significantOnly : Bool
    , onToggleSignificant : msg
    , onSetPage : Int -> msg
    , onSelectMoon : Int -> msg
    }


type alias PlanetoidsTabConfig msg =
    { page : RemoteData Http.Error PlanetoidsPage
    , significantOnly : Bool
    , onToggleSignificant : msg
    , onSetPage : Int -> msg
    , onSelectPlanetoid : Int -> msg
    }


type alias CitiesTabConfig msg =
    { page : RemoteData Http.Error CitiesPage
    , onSetPage : Int -> msg
    }


type alias AnalyisDetailGasGiantData =
    { code : String
    , records : Records
    , jumpShadowKm : Maybe Float
    , physical :
        { au : String
        , period : String
        , inclination : String
        , eccentricity : String
        , periapsis : String
        , apoapsis : String
        , mass : String
        , diameter : String
        , axialTilt : String
        , moons : String
        , hasRing : String
        }
    }


type alias AnalyisDetailPlanetoidBeltData =
    { planet : AnalyisDetailPlanetoidData
    , planetoidCount : Int
    , composition :
        { mType : String
        , sType : String
        , cType : String
        , oType : String
        }
    , belt :
        { resourceRating : String
        , bulk : String
        , span : String
        }
    }


type alias CultureTraitItem =
    { label : String
    , value : Int
    , min : Int
    , max : Int
    , lowLabel : String
    , highLabel : String
    , dm : Int
    }


type alias AnalyisDetailPlanetoidData =
    { uwp : String
    , records : Records
    , jumpShadowKm : Maybe Float
    , moons : Int
    , cityCount : Int
    , mapUrl : Maybe String
    , referenceUrl : Maybe String
    , physical :
        { au : String
        , period : String
        , inclination : String
        , eccentricity : String
        , periapsis : String
        , apoapsis : String
        , mass : String
        , density : String
        , gravity : String
        , diameter : String
        , currentTemperature : Maybe String
        , meanTemperature : String
        , periapsisTemperature : Maybe String
        , apoapsisTemperature : Maybe String
        , albedo : String
        , axialTilt : String
        , greenhouse : String
        , sizeCode : String
        , rotation : String
        , solarDay : String
        }
    , orbital :
        { orbit : String
        , retrograde : String
        , effectiveHZCODeviation : String
        , tidalLock : String
        , siderealDay : String
        , twilightZone : String
        }
    , atmosphere :
        { type_ : String
        , hazardCode : String
        , composition : String
        , bar : String
        , taint :
            { subtype : String
            , severity : String
            , persistence : String
            }
        }
    , hydrographics :
        { percentage : String
        , liquid : String
        , surfaceDistribution : String
        , geography : String
        }
    , life :
        { biomass : String
        , biocomplexity : String
        , biodiversity : String
        , compatibility : String
        , habitability : String
        , sophonts : String
        , sophont : Maybe Sophont
        }
    , starport :
        { code : String
        , quality : String
        , fuel : String
        , facilities : String
        , berthingCost : Maybe Int
        , refinedFuelCost : Maybe Int
        , unrefinedFuelCost : Maybe Int
        , starportCapacity : Maybe StarportCapacity
        }
    , social :
        { population : String
        , concentrationRating : Maybe Int
        , urbanizationPercentage : Maybe Int
        , urbanPopulation : Maybe Int
        , majorCities : Maybe Int
        , government : String
        , lawLevel : String
        , techLevel : String
        }
    , noGovernment : Bool
    , noLawLevel : Bool
    , noTechLevel : Bool
    , cultureTrait : List CultureTraitItem
    , government :
        { type_ : String
        , description : String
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



-- ── HTML LAYOUT HELPERS ──────────────────────────────────────────────────────
--
-- Small elm-ui-flavoured wrappers kept local to this module rather than
-- shared via Traveller.UI, which is still elm-ui and used by other
-- not-yet-converted modules (Sidebar, StellarObjectView, ShipTraffic,
-- TravelTable). Named to match their elm-ui counterparts so the view code
-- below reads close to its previous shape.


fill : String
fill =
    "100%"


px : Int -> String
px n =
    String.fromInt n ++ "px"


width : String -> Html.Attribute msg
width =
    HtmlAttrs.style "width"


height : String -> Html.Attribute msg
height =
    HtmlAttrs.style "height"


row : List (Html.Attribute msg) -> List (Html msg) -> Html msg
row attrs =
    Html.div (HtmlAttrs.style "display" "flex" :: attrs)


column : List (Html.Attribute msg) -> List (Html msg) -> Html msg
column attrs =
    Html.div (HtmlAttrs.style "display" "flex" :: HtmlAttrs.style "flex-direction" "column" :: attrs)


el : List (Html.Attribute msg) -> Html msg -> Html msg
el attrs child =
    Html.div attrs [ child ]


text : String -> Html msg
text =
    Html.text


none : Html msg
none =
    Html.text ""


spacing : Int -> Html.Attribute msg
spacing n =
    HtmlAttrs.style "gap" (px n)


padding : Int -> Html.Attribute msg
padding n =
    HtmlAttrs.style "padding" (px n)


paddingXY : Int -> Int -> Html.Attribute msg
paddingXY x y =
    HtmlAttrs.style "padding" (px y ++ " " ++ px x)


type alias EachSides =
    { top : Int, right : Int, bottom : Int, left : Int }


zeroEach : EachSides
zeroEach =
    { top = 0, right = 0, bottom = 0, left = 0 }


paddingEach : EachSides -> Html.Attribute msg
paddingEach sides =
    HtmlAttrs.style "padding"
        (px sides.top ++ " " ++ px sides.right ++ " " ++ px sides.bottom ++ " " ++ px sides.left)


{-| Aligns a flex item to the start of its parent's cross axis (e.g. the top
of a `row`).
-}
alignTop : Html.Attribute msg
alignTop =
    HtmlAttrs.style "align-self" "flex-start"


{-| Centers a flex item along its parent's cross axis — the horizontal axis
inside a `column`, or the vertical axis inside a `row`.
-}
centerSelf : Html.Attribute msg
centerSelf =
    HtmlAttrs.style "align-self" "center"


pointerCursor : Html.Attribute msg
pointerCursor =
    HtmlAttrs.style "cursor" "pointer"


{-| Reserves exactly this many pixels in a flex row/column and never grows
or shrinks — for a fixed-width label sitting next to a wrapping value.
-}
fixedFlex : Int -> Html.Attribute msg
fixedFlex n =
    HtmlAttrs.style "flex" ("0 0 " ++ px n)


{-| Grows to fill the remaining space in a flex row/column, alongside
`shrinkable` so long unbroken text can still wrap instead of overflowing
(flex items default to a content-based minimum size that ignores `width`).
-}
growFlex : Html.Attribute msg
growFlex =
    HtmlAttrs.style "flex" "1 1 0%"


shrinkable : Html.Attribute msg
shrinkable =
    HtmlAttrs.style "min-width" "0"


{-| A CSS custom-property-backed attribute, e.g. `bgVar "--color-panel"`, so
the value can react to the Rails `data-theme` attribute at runtime.
-}
bgVar : String -> Html.Attribute msg
bgVar varName =
    HtmlAttrs.style "background-color" ("var(" ++ varName ++ ")")


fontVar : String -> Html.Attribute msg
fontVar varName =
    HtmlAttrs.style "color" ("var(" ++ varName ++ ")")


borderColorVar : String -> Html.Attribute msg
borderColorVar varName =
    HtmlAttrs.style "border-color" ("var(" ++ varName ++ ")")


{-| Colour for section headings, titles, and other accent text — e.g. tab
codes, "Culture" section headers. Matches Rails' `.dg-subsection .label`.
-}
accentHeadingColour : Html.Attribute msg
accentHeadingColour =
    HtmlAttrs.class "text-highlight-fg"


outlineBorder : Html.Attribute msg
outlineBorder =
    HtmlAttrs.class "border-outline"


monospaceText : String -> Html msg
monospaceText someString =
    Html.span [ HtmlAttrs.class "font-mono" ] [ Html.text someString ]


groupAttrs : List (Html.Attribute msg)
groupAttrs =
    [ paddingXY 5 0, width fill, HtmlAttrs.class "analysis-data-group" ]


{-| Used by `textDisplay`/`textDisplayAttrs`, whose 150px-wide label column
is generous enough for nearly all labels but not every one (e.g.
"Econometric Infractions Admin."). Deliberately *not* `nowrap` — a fixed
width plus `nowrap` means an over-long label overflows and overlaps the
value instead of wrapping, which is worse.
-}
headerAttrs : List (Html.Attribute msg)
headerAttrs =
    [ HtmlAttrs.class "analysis-data-label text-fg-muted text-sm font-bold self-start" ]


{-| Used by the grid-based narrow displays (`textDisplayNarrow`,
`textDisplayMedium`, `taintTextDisplay` via `narrowDisplayGrid`), whose
label column is sized to `max-content` rather than a fixed pixel width —
so `nowrap` here is safe: the column is always exactly as wide as the
label needs, for any label length.
-}
headerAttrsNarrow : List (Html.Attribute msg)
headerAttrsNarrow =
    [ HtmlAttrs.class "analysis-data-label text-fg-muted text-sm font-bold whitespace-nowrap self-start" ]


valueAttrs : List (Html.Attribute msg)
valueAttrs =
    [ HtmlAttrs.class "analysis-data-value text-fg text-sm self-start" ]


{-| A two-column grid (label, value) whose first column is sized to the
widest label's `max-content` width — the CSS Grid equivalent of a
`<table>` column auto-sizing to its widest cell, so label columns never
need a guessed fixed pixel width (which either wraps or overflows/overlaps
once a label is longer than guessed). Pass `List.concat` of paired
label/value elements, e.g. `narrowDisplayGrid (List.concat [ textDisplayNarrow "A" a, textDisplayNarrow "B" b ])`.
-}
narrowDisplayGrid : List (Html msg) -> Html msg
narrowDisplayGrid children =
    Html.div
        [ HtmlAttrs.style "display" "grid"
        , HtmlAttrs.class "analysis-data-grid"
        , HtmlAttrs.style "grid-template-columns" "max-content 1fr"
        , HtmlAttrs.style "column-gap" "12px"
        , HtmlAttrs.style "row-gap" "5px"
        , HtmlAttrs.style "align-items" "start"
        ]
        children


{-| A head count with spaced thousands, as the census population is shown.
-}
formatPopulation : Int -> String
formatPopulation =
    toFloat >> format { usLocale | decimals = Exact 0, thousandSeparator = " " }


starportCapacityRows : Maybe StarportCapacity -> List ( String, String )
starportCapacityRows maybeCapacity =
    maybeCapacity |> Maybe.map StarportCapacity.rows |> Maybe.withDefault []


{-| The capacity section of the starport tab: nothing at all for worlds that
have no capacity data yet. `firstIndex` is where these values start in the
reveal strings list.
-}
starportCapacityDisplay : (Int -> String -> String) -> Int -> Maybe StarportCapacity -> List (Html msg)
starportCapacityDisplay show firstIndex maybeCapacity =
    starportCapacityRows maybeCapacity
        |> List.indexedMap (\i ( lbl, raw ) -> textDisplay lbl (show (firstIndex + i) raw))


starportCredits : Maybe Int -> String
starportCredits maybeValue =
    case maybeValue of
        Just value ->
            "Cr" ++ String.fromInt value

        Nothing ->
            "—"


{-| Refined first, then unrefined — unlabelled, see the Fuel Cost tooltip. A
missing grade shows as a dash in its own position rather than being dropped,
so a single remaining figure can't be misread as the other grade.
-}
starportFuelCostString : Maybe Int -> Maybe Int -> String
starportFuelCostString refined unrefined =
    if refined == Nothing && unrefined == Nothing then
        "—"

    else
        starportCredits refined ++ " · " ++ starportCredits unrefined


{-| Tooltip for starportFuelCostString — explains why refined fuel shows as a
dash (the starport sells unrefined fuel only) when that's the reason for it.
-}
starportFuelCostTooltip : Maybe Int -> Maybe Int -> String
starportFuelCostTooltip refined unrefined =
    if refined == Nothing && unrefined /= Nothing then
        "unrefined fuel only"

    else
        "refined · unrefined"


textDisplay : String -> String -> Html msg
textDisplay lbl val =
    textDisplayAttrs lbl val []


{-| The sophont's name; clicking it reveals its notes. Nothing when there is none.
-}
sophontDisplay : (Sophont -> msg) -> Maybe Sophont -> Html msg
sophontDisplay onSophont maybeSophont =
    case maybeSophont of
        Just sophont ->
            row
                [ width fill, paddingEach { zeroEach | top = 5 } ]
                [ el (fixedFlex 150 :: headerAttrs) (text "Sophont")
                , el (growFlex :: shrinkable :: valueAttrs) (Sophont.view onSophont sophont)
                ]

        Nothing ->
            none


{-| Like `textDisplay`, but with extra attributes on the value — e.g. a
`title` tooltip for a field with no dedicated help page to explain it.
-}
textDisplayAttrs : String -> String -> List (Html.Attribute msg) -> Html msg
textDisplayAttrs lbl val extraAttrs =
    row
        [ width fill, paddingEach { zeroEach | top = 5 } ]
        [ el (fixedFlex 150 :: headerAttrs) (text lbl)
        , el (growFlex :: shrinkable :: valueAttrs ++ extraAttrs) (monospaceText val)
        ]


{-| Returns the label and value as a pair of grid items — pass a
`List.concat` of these to `narrowDisplayGrid` rather than using this on
its own. -}
taintTextDisplay : String -> String -> List (Html msg)
taintTextDisplay lbl val =
    [ el headerAttrsNarrow (text lbl)
    , el (shrinkable :: valueAttrs) (monospaceText val)
    ]


{-| See `taintTextDisplay` — pass a `List.concat` of these to
`narrowDisplayGrid`.
-}
textDisplayNarrow : String -> String -> List (Html msg)
textDisplayNarrow lbl val =
    [ el headerAttrsNarrow (text lbl)
    , el valueAttrs (monospaceText val)
    ]


{-| See `taintTextDisplay` — pass a `List.concat` of these to
`narrowDisplayGrid`.
-}
textDisplayMedium : String -> String -> List (Html msg)
textDisplayMedium =
    textDisplayNarrow


profileFieldDisplay : String -> String -> Html msg
profileFieldDisplay lbl val =
    row [ width fill, HtmlAttrs.class "analysis-profile-field", paddingEach { zeroEach | top = 3 } ]
        [ el
            (fixedFlex 80 :: HtmlAttrs.class "text-fg-muted text-xs font-bold whitespace-nowrap self-start" :: [])
            (text lbl)
        , el [ growFlex, shrinkable, HtmlAttrs.class "text-xs self-start text-fg-bright" ] (text val)
        ]



-- ── TAB BAR ──────────────────────────────────────────────────────────────────


activeTabColour : String
activeTabColour =
    "var(--color-highlight)"


mutedTabColour : String
mutedTabColour =
    "var(--color-fg-muted)"


viewTabBar : String -> (String -> msg) -> List { id : String, label : String, code : String } -> Html msg
viewTabBar activeTab setTab tabs =
    row
        [ width fill, HtmlAttrs.class "analysis-tabs", HtmlAttrs.attribute "role" "group", HtmlAttrs.attribute "aria-label" "Object analysis sections" ]
        (List.map (viewOneTab activeTab setTab) tabs)


viewOneTab : String -> (String -> msg) -> { id : String, label : String, code : String } -> Html msg
viewOneTab activeTab setTab tab =
    if tab.id == "-" then
        el
            [ paddingEach { top = 8, left = 2, right = 2, bottom = 8 }
            , HtmlAttrs.style "color" mutedTabColour
            ]
            (column [ spacing 1, HtmlAttrs.style "align-items" "center" ]
                [ el [ HtmlAttrs.style "font-size" "15px", HtmlAttrs.class "font-bold text-center" ] (text "–")
                , el [ HtmlAttrs.style "font-size" "11px", HtmlAttrs.class "text-center" ] (text "")
                ]
            )

    else
        let
            isActive =
                tab.id == activeTab

            colour =
                if isActive then
                    "var(--color-fg-bright)"

                else
                    mutedTabColour
        in
        Html.button
            [ HtmlAttrs.type_ "button"
            , HtmlAttrs.classList [ ( "analysis-tab", True ), ( "is-active", isActive ) ]
            , HtmlAttrs.attribute "aria-pressed"
                (if isActive then
                    "true"

                 else
                    "false"
                )
            , paddingEach { top = 8, left = 12, right = 12, bottom = 8 }
            , HtmlAttrs.style "border-color"
                (if isActive then
                    activeTabColour

                 else
                    "transparent"
                )
            , HtmlAttrs.style "color" colour
            , Html.Events.onClick (setTab tab.id)
            , pointerCursor
            ]
            [ column [ spacing 1, HtmlAttrs.style "align-items" "center" ]
                [ el [ HtmlAttrs.style "font-size" "15px", HtmlAttrs.class "font-bold text-center", accentHeadingColour ] (viewTabCode tab.code)
                , el [ HtmlAttrs.style "font-size" "11px", HtmlAttrs.class "text-center" ] (text tab.label)
                ]
            ]


{-| The planetoid belt's rock cluster from the star map (`belt-icon` in
`StarSystemMap.svgDefs`), filled with `currentColor` so it takes the tab's colour.
-}
beltTabIcon : Html msg
beltTabIcon =
    Svg.svg
        [ SA.viewBox "-16 -16 32 32"
        , SA.width "18"
        , SA.height "18"
        , SA.fill "currentColor"
        , SA.style "display:inline-block;vertical-align:middle;"
        ]
        [ Svg.polygon [ SA.points "-12,-6 -7,-10 -3,-5 -6,-1 -10,-2" ] []
        , Svg.polygon [ SA.points "4,-11 10,-9 8,-4 3,-6" ] []
        , Svg.polygon [ SA.points "-10,4 -5,2 -2,7 -7,10" ] []
        , Svg.polygon [ SA.points "2,1 8,-1 11,5 7,8 3,6" ] []
        , Svg.polygon [ SA.points "-1,9 4,11 1,14 -3,12" ] []
        ]


viewTabCode : String -> Html msg
viewTabCode code =
    case String.split ":" code of
        [ "fa", faClass ] ->
            Html.i [ HtmlAttrs.class faClass ] []

        [ "svg", "belt" ] ->
            beltTabIcon

        _ ->
            text code


viewSectionHeader : String -> Html msg
viewSectionHeader title =
    Html.div [ HtmlAttrs.class "dg-subsection" ]
        [ Html.div [ HtmlAttrs.class "label" ] [ text title ]
        , Html.div [ HtmlAttrs.class "line" ] []
        ]


profileReferenceLink : Maybe String -> Html msg
profileReferenceLink maybeUrl =
    case maybeUrl of
        Just url ->
            row [ width fill, HtmlAttrs.class "analysis-profile-field", paddingEach { zeroEach | top = 3 } ]
                [ el
                    (fixedFlex 80 :: HtmlAttrs.class "text-fg-muted text-xs font-bold whitespace-nowrap self-start" :: [])
                    (text "Library")
                , Html.a
                    [ HtmlAttrs.href url
                    , HtmlAttrs.target "_blank"
                    , HtmlAttrs.rel "noopener"
                    , HtmlAttrs.style "margin" "0"
                    , growFlex
                    , shrinkable
                    , HtmlAttrs.class "text-xs self-start text-fg-bright"
                    ]
                    [ text "Reference" ]
                ]

        Nothing ->
            none


viewPlanetaryProfile : (Sophont -> msg) -> AnalyisDetailPlanetoidData -> Html msg
viewPlanetaryProfile onSophont data =
    column
        [ paddingEach { zeroEach | right = 16 }, spacing 0 ]
        [ el
            [ centerSelf
            , HtmlAttrs.style "font-size" "15px"
            , HtmlAttrs.class "analysis-uwp font-mono"
            , fontVar "--color-fg-bright"
            , paddingEach { zeroEach | top = 6, bottom = 6 }
            ]
            (text data.uwp)
        , profileFieldDisplay "Starport" (data.starport.code ++ " – " ++ data.starport.quality)
        , profileFieldDisplay "Gravity" (data.physical.gravity ++ "g")
        , profileFieldDisplay "Temperature" (data.physical.meanTemperature ++ "°C")
        , profileFieldDisplay "Hazard" data.atmosphere.hazardCode
        , if data.atmosphere.composition /= "" then
            profileFieldDisplay "Atmosphere" data.atmosphere.composition

          else
            none
        , if data.hydrographics.liquid /= "" then
            profileFieldDisplay "Liquid" data.hydrographics.liquid

          else
            none
        , profileFieldDisplay "Population" data.social.population
        , profileFieldDisplay "Government" data.social.government
        , profileFieldDisplay "Law Level" data.social.lawLevel
        , profileFieldDisplay "Tech Level" data.social.techLevel
        , profileFieldDisplay "Sophonts" data.life.sophonts
        , case data.life.sophont of
            Just sophont ->
                row [ width fill, HtmlAttrs.class "analysis-profile-field", paddingEach { zeroEach | top = 3 } ]
                    [ el (fixedFlex 80 :: HtmlAttrs.class "text-fg-muted text-xs font-bold whitespace-nowrap self-start" :: []) (text "Sophont")
                    , el [ growFlex, shrinkable, HtmlAttrs.class "text-xs self-start text-fg-bright" ] (Sophont.view onSophont sophont)
                    ]

            Nothing ->
                none
        , profileReferenceLink data.referenceUrl
        ]


viewGasGiantProfile : AnalyisDetailGasGiantData -> Html msg
viewGasGiantProfile data =
    let
        sizeDescription =
            case data.code of
                "GS" ->
                    "Small"

                "GM" ->
                    "Medium"

                "GL" ->
                    "Large"

                _ ->
                    data.code
    in
    column
        [ paddingEach { zeroEach | right = 16 }, spacing 0 ]
        [ profileFieldDisplay "Size" (data.code ++ " – " ++ sizeDescription)
        ]


viewBeltProfile : AnalyisDetailPlanetoidBeltData -> Html msg
viewBeltProfile data =
    column
        [ paddingEach { zeroEach | right = 16 }, spacing 0 ]
        [ profileFieldDisplay "Resource" data.belt.resourceRating
        , profileFieldDisplay "Bulk" data.belt.bulk
        , profileFieldDisplay "Metallic" data.composition.mType
        , profileFieldDisplay "Stony" data.composition.sType
        , profileFieldDisplay "Carbonaceous" data.composition.cType
        , profileFieldDisplay "Other" data.composition.oType
        , profileReferenceLink data.planet.referenceUrl
        ]


viewJumpShadowTable : Maybe Float -> Html msg
viewJumpShadowTable maybeKm =
    case maybeKm of
        Nothing ->
            none

        Just km ->
            if km <= 0 then
                none

            else
                let
                    mDrives =
                        [ 1, 2, 3, 4, 5, 6 ]

                    cell attrs child =
                        el
                            ([ growFlex
                             , paddingXY 0 4
                             , HtmlAttrs.style "text-align" "center"
                             , HtmlAttrs.style "white-space" "nowrap"
                             ]
                                ++ attrs
                            )
                            child

                    headerCell m =
                        cell
                            [ HtmlAttrs.class "font-bold border-b"
                            , HtmlAttrs.style "font-size" "11px"
                            , fontVar "--color-fg"
                            , outlineBorder
                            ]
                            (text ("M" ++ String.fromInt m))

                    timeCell m =
                        let
                            secs =
                                TravelCalc.travelTimeInSeconds km m

                            t =
                                TravelCalc.travelTimeHoursDays secs
                        in
                        cell [ HtmlAttrs.style "font-size" "12px", HtmlAttrs.class "font-mono" ] (text t)
                in
                column [ width fill, HtmlAttrs.class "analysis-jump", paddingEach { zeroEach | top = 8 } ]
                    [ viewSectionHeader "Safe Jump Distance"
                    , row [] (List.map headerCell mDrives)
                    , row [] (List.map timeCell mDrives)
                    ]


toHexChar : Int -> String
toHexChar n =
    if n < 10 then
        String.fromInt n

    else
        case n of
            10 ->
                "A"

            11 ->
                "B"

            12 ->
                "C"

            13 ->
                "D"

            14 ->
                "E"

            15 ->
                "F"

            16 ->
                "G"

            17 ->
                "H"

            18 ->
                "J"

            19 ->
                "K"

            20 ->
                "L"

            21 ->
                "M"

            22 ->
                "N"

            _ ->
                String.fromInt n


viewCultureGauge : CultureTraitItem -> Html msg
viewCultureGauge trait =
    let
        range =
            toFloat (trait.max - trait.min)

        pct =
            if range <= 0 then
                50.0

            else
                (toFloat (trait.value - trait.min) / range) * 100.0

        clampedPct =
            max 0.0 (min 100.0 pct)

        dm =
            trait.dm

        hexVal =
            toHexChar trait.value

        caretLeft =
            String.fromFloat clampedPct ++ "%"
    in
    column [ width fill, spacing 4 ]
        [ el [ HtmlAttrs.style "font-size" "12px", fontVar "--color-fg-muted", HtmlAttrs.class "font-bold" ] (text trait.label)
        , el [ width fill, paddingEach { zeroEach | top = 4 } ]
            (Html.div
                []
                [ Html.div
                    [ HtmlAttrs.style "position" "relative"
                    , HtmlAttrs.style "height" "16px"
                    ]
                    [ Html.div
                        [ HtmlAttrs.style "position" "absolute"
                        , HtmlAttrs.style "top" "50%"
                        , HtmlAttrs.style "left" "0"
                        , HtmlAttrs.style "right" "0"
                        , HtmlAttrs.style "height" "1px"
                        , HtmlAttrs.style "background-color" "var(--color-gauge-line)"
                        , HtmlAttrs.style "transform" "translateY(-50%)"
                        ]
                        []
                    , Html.div
                        [ HtmlAttrs.style "position" "absolute"
                        , HtmlAttrs.style "top" "50%"
                        , HtmlAttrs.style "left" caretLeft
                        , HtmlAttrs.style "transform" "translateX(-50%) translateY(-50%)"
                        , HtmlAttrs.style "font-size" "10px"
                        , HtmlAttrs.style "color" "var(--color-highlight)"
                        ]
                        [ Html.text "▲" ]
                    ]
                , Html.div
                    [ HtmlAttrs.style "display" "flex"
                    , HtmlAttrs.style "justify-content" "space-between"
                    , HtmlAttrs.style "font-size" "11px"
                    , HtmlAttrs.style "color" "var(--color-fg-muted)"
                    , HtmlAttrs.style "margin-top" "2px"
                    ]
                    [ Html.span [] [ Html.text trait.lowLabel ]
                    , Html.span
                        [ HtmlAttrs.style "font-family" "monospace"
                        , HtmlAttrs.style "color" "var(--color-fg)"
                        ]
                        [ Html.text hexVal
                        , if dm /= 0 then
                            Html.text (" DM: ±" ++ String.fromInt dm)

                          else
                            Html.text ""
                        ]
                    , Html.span [] [ Html.text trait.highLabel ]
                    ]
                ]
            )
        ]


{-| Main view for object analysis detail overlay.
-}
viewObjectAnalysisDetail : (Sophont -> msg) -> Int -> msg -> msg -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> Int -> StarOrbitMap.ResizeConfig msg -> Maybe Int -> AnalysisDetail -> Html msg
viewObjectAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig zIndex starMapResizeConfig recordId data =
    case data of
        AnalyisDetailStar detailHeader starData ->
            StarOrbitMap.viewModal
                { close = closeMsg, noOp = noOpMsg, onSelectObject = onSelectObject, zIndex = zIndex }
                starMapResizeConfig
                detailHeader.header
                (starStatItems starData)
                starData.showNames
                starData.primaryStarData
                starData.children

        _ ->
            viewNonStarAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig zIndex recordId data


starStatItems : AnalyisDetailStarData -> List StarOrbitMap.StatItem
starStatItems data =
    [ { label = "Temperature", value = data.temperature }
    , { label = "Age", value = data.age }
    , { label = "Mass", value = data.mass }
    , { label = "Diameter", value = data.diameter }
    , { label = "Luminosity", value = data.luminosity }
    , { label = "Min. Orbit", value = data.minimumOrbit }
    , { label = "HZCO", value = data.hzco }
    , { label = "Jump Shadow", value = data.jumpShadow }
    ]


viewNonStarAnalysisDetail : (Sophont -> msg) -> Int -> msg -> msg -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> Int -> Maybe Int -> AnalysisDetail -> Html msg
viewNonStarAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig zIndex recordId data =
    let
        profileLayout profile records content_ =
            row [ HtmlAttrs.class "analysis-layout" ]
                [ column
                    [ HtmlAttrs.class "analysis-profile" ]
                    [ el [ HtmlAttrs.class "analysis-eyebrow" ] (text "World profile")
                    , profile
                    , if isReferee then
                        case recordId of
                            Just id ->
                                column [ width fill, HtmlAttrs.style "margin-top" "20px" ]
                                    [ Records.viewEditor "StellarObject" id "analysis" ]

                            Nothing ->
                                none

                      else
                        none
                    ]
                , column [ growFlex, shrinkable, HtmlAttrs.class "analysis-content", alignTop ]
                    [ content_ ]
                ]

        planetaryModalWidth =
            1280

        ( header, content, modalWidth ) =
            case data of
                AnalyisDetailTerrestialPlanet detailHeader sharedPData ->
                    ( detailHeader.header
                    , profileLayout (viewPlanetaryProfile onSophont sharedPData) sharedPData.records (viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee True onSelectObject moonsTabConfig citiesTabConfig sharedPData)
                    , planetaryModalWidth
                    )

                AnalyisDetailPlanetoid detailHeader sharedPData ->
                    ( detailHeader.header
                    , profileLayout (viewPlanetaryProfile onSophont sharedPData) sharedPData.records (viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee False onSelectObject moonsTabConfig citiesTabConfig sharedPData)
                    , planetaryModalWidth
                    )

                AnalyisDetailGasGiant detailHeader sharedGGData ->
                    ( detailHeader.header
                    , profileLayout (viewGasGiantProfile sharedGGData) sharedGGData.records (viewGasGiantAnalysisDetail timeChars activeTab setTab isReferee onSelectObject moonsTabConfig sharedGGData)
                    , 900
                    )

                AnalyisDetailPlanetoidBelt detailHeader sharePBData ->
                    ( detailHeader.header
                    , profileLayout (viewBeltProfile sharePBData) sharePBData.planet.records (viewPlanetoidBeltAnalysisDetail onSophont timeChars activeTab setTab isReferee onSelectObject planetoidsTabConfig citiesTabConfig sharePBData)
                    , 1280
                    )

                AnalyisDetailStar detailHeader _ ->
                    -- unreachable: viewObjectAnalysisDetail dispatches stars to StarOrbitMap.viewModal above
                    ( detailHeader.header, none, 750 )
    in
    Html.div
        [ HtmlAttrs.class "analysis-backdrop"
        , HtmlAttrs.style "position" "fixed"
        , HtmlAttrs.style "inset" "0"
        , HtmlAttrs.style "display" "flex"
        , HtmlAttrs.style "align-items" "center"
        , HtmlAttrs.style "justify-content" "center"
        , HtmlAttrs.style "z-index" (String.fromInt zIndex)

        -- elm-ui's injected stylesheet sets `white-space: pre` on every
        -- `column`-rendered element, including this modal's elm-ui
        -- ancestors; since `white-space` inherits, that leaks into this
        -- plain-Html subtree (mounted via `Element.html`) and silences
        -- normal text wrapping unless reset here.
        , HtmlAttrs.style "white-space" "normal"
        , Html.Events.onClick closeMsg
        ]
        [ column
            [ Html.Events.stopPropagationOn "click" (Json.Decode.succeed ( noOpMsg, True ))
            , HtmlAttrs.class "analysis-console"
            , HtmlAttrs.attribute "role" "dialog"
            , HtmlAttrs.attribute "aria-modal" "true"
            , HtmlAttrs.attribute "aria-label" (header ++ " — stellar object analysis")
            , width (px modalWidth)
            ]
            [ row
                [ width fill, HtmlAttrs.class "analysis-header" ]
                [ column [ spacing 4 ]
                    [ el [ HtmlAttrs.class "analysis-eyebrow" ] (text "Stellar cartography / object analysis")
                    , Html.h2 [ HtmlAttrs.class "analysis-title" ] [ text header ]
                    ]
                , Html.button
                    [ HtmlAttrs.type_ "button"
                    , HtmlAttrs.class "analysis-close"
                    , HtmlAttrs.attribute "aria-label" "Close object analysis"
                    , Html.Events.onClick closeMsg
                    ]
                    [ text "✕" ]
                ]
            , content
            ]
        ]


viewGovernmentDetail : (Int -> String -> String) -> AnalyisDetailPlanetoidData -> Html msg
viewGovernmentDetail show data =
    if data.noGovernment then
        column [ width fill ] [ textDisplay "Government" "No government (population 0)." ]

    else
        let
            g =
                data.government
        in
        column [ width fill ]
            [ column groupAttrs
                [ textDisplay "Government" <| show 49 data.social.government
                , if g.description /= "" then
                    textDisplay "Description" <| show 51 g.description

                  else
                    none
                ]
            , if g.judicial /= "" || g.executive /= "" || g.legislative /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Structure"
                    , column groupAttrs
                        [ if g.judicial /= "" then
                            textDisplay "Judicial" <| show 52 g.judicial

                          else
                            none
                        , if g.executive /= "" then
                            textDisplay "Executive" <| show 53 g.executive

                          else
                            none
                        , if g.legislative /= "" then
                            textDisplay "Legislative" <| show 54 g.legislative

                          else
                            none
                        ]
                    ]

              else
                none
            , if g.authority /= "" || g.centralisation /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Characteristics"
                    , column groupAttrs
                        [ if g.authority /= "" then
                            textDisplay "Authority" <| show 55 g.authority

                          else
                            none
                        , if g.centralisation /= "" then
                            textDisplay "Centralisation" <| show 56 g.centralisation

                          else
                            none
                        ]
                    ]

              else
                none
            ]


viewLawLevelDetail : (Int -> String -> String) -> AnalyisDetailPlanetoidData -> Html msg
viewLawLevelDetail show data =
    if data.noLawLevel then
        column [ width fill ] [ textDisplay "Law Level" "No law level (population 0)." ]

    else
        let
            sc =
                data.lawSubClassifications

            ch =
                data.lawCharacteristics
        in
        column [ width fill ]
            [ column groupAttrs
                [ textDisplay "Law Level" <| show 57 data.social.lawLevel
                ]
            , if sc.weaponsAndArmour /= "" || sc.criminalLaw /= "" || sc.economicLaw /= "" || sc.privateLaw /= "" || sc.personalRights /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Sub-Classifications"
                    , column groupAttrs
                        [ if sc.weaponsAndArmour /= "" then
                            textDisplay "Weapons & Armour" <| show 58 sc.weaponsAndArmour

                          else
                            none
                        , if sc.criminalLaw /= "" then
                            textDisplay "Criminal Law" <| show 59 sc.criminalLaw

                          else
                            none
                        , if sc.economicLaw /= "" then
                            textDisplay "Economic Law" <| show 60 sc.economicLaw

                          else
                            none
                        , if sc.privateLaw /= "" then
                            textDisplay "Private Law" <| show 61 sc.privateLaw

                          else
                            none
                        , if sc.personalRights /= "" then
                            textDisplay "Personal Rights" <| show 62 sc.personalRights

                          else
                            none
                        ]
                    ]

              else
                none
            , if ch.uniformity /= "" || ch.judicialSystem /= "" || ch.deathPenalty /= "" || ch.presumedInnocence /= "" || ch.econometricInfractionsAdministrative /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Characteristics"
                    , column groupAttrs
                        [ if ch.uniformity /= "" then
                            textDisplay "Law Uniformity" <| show 63 ch.uniformity

                          else
                            none
                        , if ch.judicialSystem /= "" then
                            textDisplay "Judicial System" <| show 64 ch.judicialSystem

                          else
                            none
                        , if ch.deathPenalty /= "" then
                            textDisplay "Death Penalty" <| show 65 ch.deathPenalty

                          else
                            none
                        , if ch.presumedInnocence /= "" then
                            textDisplay "Presumed Innocence" <| show 66 ch.presumedInnocence

                          else
                            none
                        , if ch.econometricInfractionsAdministrative /= "" then
                            textDisplay "Econometric Infractions Admin." <| show 67 ch.econometricInfractionsAdministrative

                          else
                            none
                        ]
                    ]

              else
                none
            ]


viewTechLevelDetail : (Int -> String -> String) -> AnalyisDetailPlanetoidData -> Html msg
viewTechLevelDetail show data =
    if data.noTechLevel then
        column [ width fill ] [ textDisplay "Tech Level" "No tech level (population 0)." ]

    else
        let
            td =
                data.techDetail

            capDefs =
                [ ( "Energy", td.energy, 70 )
                , ( "Electronics", td.electronics, 71 )
                , ( "Manufacturing", td.manufacturing, 72 )
                , ( "Medical", td.medical, 73 )
                , ( "Environmental", td.environmental, 74 )
                , ( "Land Transport", td.land, 75 )
                , ( "Water Transport", td.sea, 76 )
                , ( "Air Transport", td.air, 77 )
                , ( "Space Transport", td.space, 78 )
                , ( "Personal Military", td.personalMilitary, 79 )
                , ( "Heavy Military", td.heavyMilitary, 80 )
                ]

            hasCaps =
                List.any (\( _, raw, _ ) -> raw /= "") capDefs
        in
        column [ width fill ]
            [ column groupAttrs
                [ textDisplay "Tech Level" <| show 68 data.social.techLevel
                , if td.descriptor /= "" then
                    textDisplay "Descriptor" <| show 69 td.descriptor

                  else
                    none
                ]
            , if hasCaps then
                column [ width fill ]
                    [ viewSectionHeader "Capabilities"
                    , column groupAttrs
                        (capDefs
                            |> List.filter (\( _, raw, _ ) -> raw /= "")
                            |> List.map (\( lbl, raw, idx ) -> textDisplay lbl (show idx raw))
                        )
                    ]

              else
                none
            ]


viewPlanetoidAnalysisDetail : (Sophont -> msg) -> Int -> String -> (String -> msg) -> Bool -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> CitiesTabConfig msg -> AnalyisDetailPlanetoidData -> Html msg
viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee showMoonsTab onSelectObject moonsTabConfig citiesTabConfig data =
    let
        firstTabIndex =
            case safeTab of
                "starport" ->
                    84

                "physical" ->
                    12

                "atmo" ->
                    25

                "hydro" ->
                    31

                "pop" ->
                    34

                "gov" ->
                    52

                "law" ->
                    60

                "tech" ->
                    71

                _ ->
                    0

        tabOffset =
            Array.get firstTabIndex counts |> Maybe.withDefault 0

        show index str =
            let
                offset =
                    timeChars - ((Array.get index counts |> Maybe.withDefault 0) - tabOffset)
            in
            if timeChars < 0 then
                ""

            else
                String.left offset str

        -- Culture trait labels padded to exactly 8 slots so gov/law/tech indices are stable
        cultureLabels =
            let
                ls =
                    List.map .label data.cultureTrait
            in
            ls ++ List.repeat (max 0 (8 - List.length ls)) ""

        strings =
            -- 0–6: orbital tab
            [ data.orbital.orbit
            , data.physical.au
            , data.orbital.effectiveHZCODeviation
            , data.physical.period
            , data.orbital.retrograde
            , data.physical.inclination
            , data.physical.eccentricity

            -- 7–8: orbital tab (periapsis/apoapsis)
            , data.physical.periapsis
            , data.physical.apoapsis

            -- 9–11: orbital tab (tidal lock, sidereal day, twilight zone)
            , data.orbital.tidalLock
            , data.orbital.siderealDay
            , data.orbital.twilightZone

            -- 12–24: physical tab
            , data.physical.sizeCode
            , data.physical.diameter
            , data.physical.mass
            , data.physical.density
            , data.physical.gravity
            , data.physical.currentTemperature |> Maybe.withDefault ""
            , data.physical.meanTemperature
            , data.physical.periapsisTemperature |> Maybe.withDefault ""
            , data.physical.apoapsisTemperature |> Maybe.withDefault ""
            , data.physical.rotation
            , data.physical.axialTilt
            , data.physical.albedo
            , data.physical.greenhouse

            -- 25–30: atmo tab
            , data.atmosphere.type_
            , data.atmosphere.bar
            , data.atmosphere.hazardCode
            , data.atmosphere.taint.subtype
            , data.atmosphere.taint.severity
            , data.atmosphere.taint.persistence

            -- 31–33: hydro tab
            , data.hydrographics.percentage
            , data.hydrographics.liquid
            , data.hydrographics.surfaceDistribution

            -- 34–43: pop tab
            , data.social.population
            , data.social.concentrationRating |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , data.social.urbanizationPercentage |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , data.social.majorCities |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , data.life.biomass
            , data.life.biocomplexity
            , data.life.biodiversity
            , data.life.compatibility
            , data.life.habitability
            , data.life.sophonts
            ]
                -- 44–51: culture (8 fixed slots)
                ++ cultureLabels
                -- 52–59: gov tab
                ++ [ data.social.government
                   , data.government.type_
                   , data.government.description
                   , data.government.judicial
                   , data.government.executive
                   , data.government.legislative
                   , data.government.authority
                   , data.government.centralisation
                   ]
                -- 60–70: law tab
                ++ [ data.social.lawLevel
                   , data.lawSubClassifications.weaponsAndArmour
                   , data.lawSubClassifications.criminalLaw
                   , data.lawSubClassifications.economicLaw
                   , data.lawSubClassifications.privateLaw
                   , data.lawSubClassifications.personalRights
                   , data.lawCharacteristics.uniformity
                   , data.lawCharacteristics.judicialSystem
                   , data.lawCharacteristics.deathPenalty
                   , data.lawCharacteristics.presumedInnocence
                   , data.lawCharacteristics.econometricInfractionsAdministrative
                   ]
                -- 71–83: tech tab
                ++ [ data.social.techLevel
                   , data.techDetail.descriptor
                   , data.techDetail.energy
                   , data.techDetail.electronics
                   , data.techDetail.manufacturing
                   , data.techDetail.medical
                   , data.techDetail.environmental
                   , data.techDetail.land
                   , data.techDetail.sea
                   , data.techDetail.air
                   , data.techDetail.space
                   , data.techDetail.personalMilitary
                   , data.techDetail.heavyMilitary
                   ]
                -- 84–89: starport tab
                ++ [ data.starport.code
                   , data.starport.quality
                   , data.starport.fuel
                   , data.starport.facilities
                   , starportCredits data.starport.berthingCost
                   , starportFuelCostString data.starport.refinedFuelCost data.starport.unrefinedFuelCost
                   ]
                -- 90: physical tab (solar day), kept after the fixed slots so earlier indexes don't move
                ++ [ data.physical.solarDay ]
                -- starport capacity rows follow, when the world has them
                ++ List.map Tuple.second (starportCapacityRows data.starport.starportCapacity)

        counts =
            List.Extra.scanl (\word total -> total + (floor <| sqrt <| toFloat <| String.length word)) 0 strings
                |> Array.fromList

        uc i =
            let
                s =
                    String.slice i (i + 1) data.uwp
            in
            if String.isEmpty s then
                "⊕"

            else
                s

        tabs =
            [ { id = "orbital", label = "Orbital", code = "⊕" }
            , { id = "starport", label = "Starport", code = uc 0 }
            , { id = "physical", label = "Physical", code = uc 1 }
            , { id = "atmo", label = "Atmo", code = uc 2 }
            , { id = "hydro", label = "Hydro", code = uc 3 }
            , { id = "pop", label = "Pop", code = uc 4 }
            , { id = "gov", label = "Gov", code = uc 5 }
            , { id = "law", label = "Law", code = uc 6 }
            , { id = "-", label = "", code = "–" }
            , { id = "tech", label = "Tech", code = uc 8 }
            , { id = "map", label = "Map", code = "fa:fa-regular fa-map" }
            ]
                ++ (if showMoonsTab then
                        [ { id = "moons", label = "Moons (" ++ String.fromInt data.moons ++ ")", code = "☾" } ]

                    else
                        []
                   )
                ++ [ { id = "cities", label = "Cities (" ++ String.fromInt data.cityCount ++ ")", code = "fa:fa-regular fa-city" }
                   , { id = "notes", label = "Notes", code = "fa:fa-regular fa-note-sticky" }
                   ]

        safeTab =
            if List.any (\t -> t.id == activeTab && t.id /= "-") tabs then
                activeTab

            else
                "orbital"

        tabContent =
            case safeTab of
                "moons" ->
                    viewMoonsTab moonsTabConfig

                "cities" ->
                    viewCitiesTab citiesTabConfig

                "notes" ->
                    Records.viewForReferee isReferee (Records.withTags (Just []) data.records)

                "map" ->
                    viewMapTab data.mapUrl

                "starport" ->
                    column groupAttrs
                        ([ textDisplay "Starport Class" <| show 84 data.starport.code
                        , textDisplay "Quality" <| show 85 data.starport.quality
                        , if data.starport.facilities /= "None" then
                            textDisplay "Facilities" <| show 87 data.starport.facilities

                          else
                            none
                        , textDisplay "Berthing" <| show 88 (starportCredits data.starport.berthingCost)
                        , textDisplayAttrs "Fuel Cost"
                            (show 89 (starportFuelCostString data.starport.refinedFuelCost data.starport.unrefinedFuelCost))
                            [ HtmlAttrs.title (starportFuelCostTooltip data.starport.refinedFuelCost data.starport.unrefinedFuelCost), HtmlAttrs.style "cursor" "help" ]
                         ]
                            ++ starportCapacityDisplay show 91 data.starport.starportCapacity
                        )

                "physical" ->
                    column [ width fill ]
                        [ viewSectionHeader "Physical Data"
                        , row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayMedium ("Diameter (" ++ show 12 data.physical.sizeCode ++ ")") <| show 13 data.physical.diameter
                                    , textDisplayMedium "Mass" <|
                                        let
                                            m =
                                                show 14 data.physical.mass
                                        in
                                        if m == "—" || m == "" then
                                            m

                                        else
                                            m ++ " ☉"
                                    , textDisplayMedium "Density" <|
                                        let
                                            d =
                                                show 15 data.physical.density
                                        in
                                        if d == "—" || d == "" then
                                            d

                                        else
                                            d ++ " ☉"
                                    , textDisplayMedium "Gravity (G)" <| show 16 data.physical.gravity
                                    ]
                            ]
                        , viewSectionHeader "Environmental Data"
                        , row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ if data.physical.currentTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Current Temp" <| show 17 (data.physical.currentTemperature |> Maybe.withDefault "")
                                    , textDisplayNarrow "Temperature" <| show 18 data.physical.meanTemperature
                                    , if data.physical.periapsisTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Periapsis Temp" <| show 19 (data.physical.periapsisTemperature |> Maybe.withDefault "")
                                    , if data.physical.apoapsisTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Apoapsis Temp" <| show 20 (data.physical.apoapsisTemperature |> Maybe.withDefault "")
                                    , textDisplayNarrow "Rotation (sidereal)" <| show 21 data.physical.rotation
                                    , if data.physical.solarDay == "" then
                                        []

                                      else
                                        textDisplayNarrow "Solar Day" <| show 90 data.physical.solarDay
                                    , textDisplayNarrow "Axial Tilt" <| show 22 data.physical.axialTilt
                                    , textDisplayNarrow "Albedo" <| show 23 data.physical.albedo
                                    , textDisplayNarrow "Greenhouse" <| show 24 data.physical.greenhouse
                                    ]
                            ]
                        ]

                "atmo" ->
                    column groupAttrs
                        [ textDisplay "Type" <| show 25 data.atmosphere.type_
                        , textDisplay "BAR" <| show 26 data.atmosphere.bar
                        , textDisplay "Hazard Code" <| show 27 data.atmosphere.hazardCode
                        , textDisplay "Taint Subtype" <| show 28 data.atmosphere.taint.subtype
                        , textDisplay "Taint Severity" <| show 29 data.atmosphere.taint.severity
                        , textDisplay "Taint Persistence" <| show 30 data.atmosphere.taint.persistence
                        ]

                "hydro" ->
                    column groupAttrs
                        [ textDisplay "Percentage" <| show 31 data.hydrographics.percentage
                        , if data.hydrographics.liquid /= "" then
                            textDisplay "Liquid" <| show 32 data.hydrographics.liquid

                          else
                            none
                        , textDisplay "Surface Distribution" <| show 33 data.hydrographics.surfaceDistribution
                        , if data.hydrographics.geography /= "" then
                            -- shares the distribution's reveal slot so the later slot indices stay put
                            textDisplay "Geography" <| show 33 data.hydrographics.geography

                          else
                            none
                        ]

                "pop" ->
                    let
                        cultureRow1 =
                            List.take 4 data.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (41 + i) ct.label /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )

                        cultureRow2 =
                            List.drop 4 data.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (45 + i) ct.label /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )
                    in
                    column [ width fill ]
                        [ viewSectionHeader "Population"
                        , column groupAttrs
                            [ textDisplay "Population" <| show 34 data.social.population
                            , textDisplay "Concentration Rating"
                                (let
                                    s =
                                        show 35 (data.social.concentrationRating |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if data.social.concentrationRating == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Urbanisation %"
                                (let
                                    s =
                                        show 36 (data.social.urbanizationPercentage |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if data.social.urbanizationPercentage == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Urban Population"
                                (let
                                    s =
                                        show 36 (data.social.urbanPopulation |> Maybe.map formatPopulation |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if data.social.urbanPopulation == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Major Cities"
                                (let
                                    s =
                                        show 37 (data.social.majorCities |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if data.social.majorCities == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            ]
                        , viewSectionHeader "Life"
                        , column groupAttrs
                            [ textDisplay "Biomass" <| show 38 data.life.biomass
                            , textDisplay "Biocomplexity" <| show 39 data.life.biocomplexity
                            , textDisplay "Biodiversity" <| show 40 data.life.biodiversity
                            , textDisplay "Compatibility" <| show 41 data.life.compatibility
                            , textDisplay "Habitability" <| show 42 data.life.habitability
                            , textDisplay "Sophonts" <| show 43 data.life.sophonts
                            , sophontDisplay onSophont data.life.sophont
                            ]
                        , if isReferee && not (List.isEmpty data.cultureTrait) then
                            column [ width fill ]
                                [ viewSectionHeader "Culture"
                                , column [ spacing 12, width fill, paddingEach { zeroEach | top = 8 } ]
                                    [ row [ spacing 16, width fill ] cultureRow1
                                    , row [ spacing 16, width fill ] cultureRow2
                                    ]
                                ]

                          else
                            none
                        ]

                "gov" ->
                    viewGovernmentDetail (\i -> show (i + 3)) data

                "law" ->
                    viewLawLevelDetail (\i -> show (i + 3)) data

                "tech" ->
                    viewTechLevelDetail (\i -> show (i + 3)) data

                _ ->
                    column [ width fill ]
                        [ row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayNarrow "Orbit" <| show 0 data.orbital.orbit
                                    , textDisplayNarrow "AU" <| show 1 data.physical.au
                                    , textDisplayNarrow "HZCO Dev" <| show 2 data.orbital.effectiveHZCODeviation
                                    , textDisplayNarrow "Period (yrs)" <| show 3 data.physical.period
                                    , textDisplayNarrow "Retrograde" <| show 4 data.orbital.retrograde
                                    , textDisplayNarrow "Inclination" <| show 5 data.physical.inclination
                                    , textDisplayNarrow "Eccentricity" <| show 6 data.physical.eccentricity
                                    , textDisplayNarrow "Periapsis" <| show 7 data.physical.periapsis
                                    , textDisplayNarrow "Apoapsis" <| show 8 data.physical.apoapsis
                                    , if data.orbital.tidalLock == "" then
                                        []

                                      else
                                        textDisplayNarrow "Tidal Effect" <| show 9 data.orbital.tidalLock
                                    , if data.orbital.siderealDay == "" then
                                        []

                                      else
                                        textDisplayNarrow "Sidereal Day" <| show 10 data.orbital.siderealDay
                                    , if data.orbital.twilightZone == "" then
                                        []

                                      else
                                        textDisplayNarrow "Twilight Zone" <| show 11 data.orbital.twilightZone
                                    ]
                            ]
                        , viewJumpShadowTable data.jumpShadowKm
                        ]
    in
    column [ width fill ]
        [ viewTabBar safeTab setTab tabs
        , el [ HtmlAttrs.class "analysis-tab-content", width fill ] tabContent
        ]


viewGasGiantAnalysisDetail : Int -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> AnalyisDetailGasGiantData -> Html msg
viewGasGiantAnalysisDetail timeChars activeTab setTab isReferee onSelectObject moonsTabConfig data =
    let
        firstTabIndex =
            case safeTab of
                "physical" ->
                    6

                _ ->
                    0

        tabOffset =
            Array.get firstTabIndex counts |> Maybe.withDefault 0

        show index str =
            let
                offset =
                    timeChars - ((Array.get index counts |> Maybe.withDefault 0) - tabOffset)
            in
            if timeChars < 0 then
                ""

            else
                String.left offset str

        strings =
            [ data.physical.au
            , data.physical.period
            , data.physical.inclination
            , data.physical.eccentricity
            , data.physical.periapsis
            , data.physical.apoapsis
            , data.physical.mass
            , data.physical.diameter
            , data.physical.axialTilt
            , data.physical.moons
            , data.physical.hasRing
            ]

        counts =
            List.Extra.scanl (\word total -> total + (floor <| sqrt <| toFloat <| String.length word)) 0 strings
                |> Array.fromList

        tabs =
            [ { id = "orbital", label = "Orbital", code = "⊕" }
            , { id = "physical", label = "Physical", code = "⊕" }
            , { id = "moons", label = "Moons (" ++ data.physical.moons ++ ")", code = "☾" }
            , { id = "notes", label = "Notes", code = "fa:fa-regular fa-note-sticky" }
            ]

        safeTab =
            if List.any (\t -> t.id == activeTab) tabs then
                activeTab

            else
                "orbital"

        tabContent =
            case safeTab of
                "physical" ->
                    row (spacing 40 :: groupAttrs)
                        [ narrowDisplayGrid <|
                            List.concat
                                [ textDisplayMedium "Mass" <|
                                    let
                                        m =
                                            show 6 data.physical.mass
                                    in
                                    if m == "—" || m == "" then
                                        m

                                    else
                                        m ++ " ☉"
                                , textDisplayMedium "Diameter (km)" <| show 7 data.physical.diameter
                                , textDisplayMedium "Axial Tilt" <| show 8 data.physical.axialTilt
                                ]
                        , narrowDisplayGrid (textDisplayNarrow "Rings" <| show 10 data.physical.hasRing)
                        ]

                "moons" ->
                    viewMoonsTab moonsTabConfig

                "notes" ->
                    Records.viewForReferee isReferee (Records.withTags (Just []) data.records)

                _ ->
                    column [ width fill ]
                        [ row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayNarrow "AU" <| show 0 data.physical.au
                                    , textDisplayNarrow "Period (yrs)" <| show 1 data.physical.period
                                    , textDisplayNarrow "Inclination" <| show 2 data.physical.inclination
                                    , textDisplayNarrow "Eccentricity" <| show 3 data.physical.eccentricity
                                    , textDisplayNarrow "Periapsis" <| show 4 data.physical.periapsis
                                    , textDisplayNarrow "Apoapsis" <| show 5 data.physical.apoapsis
                                    ]
                            ]
                        , viewJumpShadowTable data.jumpShadowKm
                        ]
    in
    column [ width fill ]
        [ viewTabBar safeTab setTab tabs
        , el [ HtmlAttrs.class "analysis-tab-content", width fill ] tabContent
        ]


viewSignificantToggle : Bool -> msg -> Html msg
viewSignificantToggle checked toggle =
    Html.label [ HtmlAttrs.class "analysis-list-filter" ]
        [ Html.input
            [ HtmlAttrs.type_ "checkbox"
            , HtmlAttrs.class "analysis-toggle-input"
            , HtmlAttrs.attribute "role" "switch"
            , HtmlAttrs.checked checked
            , Html.Events.onCheck (\_ -> toggle)
            ]
            []
        , Html.span [ HtmlAttrs.class "analysis-toggle-track", HtmlAttrs.attribute "aria-hidden" "true" ]
            [ Html.span [ HtmlAttrs.class "analysis-toggle-knob" ] [] ]
        , Html.span [] [ text "Significant only" ]
        ]


viewMoonsTab : MoonsTabConfig msg -> Html msg
viewMoonsTab moonsTabConfig =
    let
        checkboxRow =
            viewSignificantToggle moonsTabConfig.significantOnly moonsTabConfig.onToggleSignificant

        headerCell alignAttrs label =
            el
                ([ HtmlAttrs.style "font-size" "11px"
                 , HtmlAttrs.class "font-bold"
                 , fontVar "--color-fg-muted"
                 , paddingEach { left = 8, right = 8, top = 0, bottom = 6 }
                 , HtmlAttrs.class "border-b"
                 , outlineBorder
                 , HtmlAttrs.style "white-space" "nowrap"
                 ]
                    ++ alignAttrs
                )
                (text label)

        bodyCell moonId alignAttrs content =
            el
                ([ HtmlAttrs.style "font-size" "13px"
                 , paddingEach { left = 8, right = 8, top = 6, bottom = 6 }
                 , pointerCursor
                 , Html.Events.onClick (moonsTabConfig.onSelectMoon moonId)
                 ]
                    ++ alignAttrs
                )
                content

        formatOrbit orbit =
            Round.round
                (if orbit < 10 then
                    1

                 else
                    0
                )
                orbit

        -- rings have no detail view, so their cells are not clickable
        ringCell alignAttrs content =
            el
                ([ HtmlAttrs.style "font-size" "13px"
                 , paddingEach { left = 8, right = 8, top = 6, bottom = 6 }
                 ]
                    ++ alignAttrs
                )
                content

        orbitKm diameter orbit =
            diameter
                |> Maybe.andThen
                    (\value ->
                        if value > 0 then
                            let
                                distance =
                                    orbit * value

                                decimalPlaces number =
                                    if number == 0 then
                                        0

                                    else
                                        2 - floor (logBase 10 (abs number))

                                rounded =
                                    Round.roundNum (decimalPlaces distance) distance
                            in
                            Just (format { usLocale | decimals = Exact (max 0 (decimalPlaces rounded)) } rounded)

                        else
                            Nothing
                    )
                |> Maybe.withDefault "—"

        moonRow diameter moon =
            ( moon.orbit
            , [ Html.div
                    [ HtmlAttrs.class "analysis-moon-row"
                    , HtmlAttrs.attribute "role" "button"
                    , HtmlAttrs.tabindex 0
                    , HtmlAttrs.attribute "aria-label" ("Inspect " ++ (moon.name |> Maybe.withDefault moon.orbitSequence))
                    , Html.Events.on "keydown"
                        (Json.Decode.field "key" Json.Decode.string
                            |> Json.Decode.andThen
                                (\key ->
                                    if key == "Enter" then
                                        Json.Decode.succeed (moonsTabConfig.onSelectMoon moon.id)

                                    else
                                        Json.Decode.fail "Not an activation key"
                                )
                        )
                    ]
                    [ bodyCell moon.id [] (text (moon.name |> Maybe.withDefault moon.orbitSequence))
                    , bodyCell moon.id [ HtmlAttrs.class "text-right font-mono" ] (text (orbitKm diameter moon.orbit))
                    , bodyCell moon.id [ HtmlAttrs.class "font-mono" ] (text (Maybe.withDefault "" moon.uwp))
                    ]
              ]
            )

        ringRow diameter ring =
            ( ring.orbit
            , [ Html.div [ HtmlAttrs.class "analysis-moon-row" ]
                    [ ringCell [] (text (ring.name |> Maybe.withDefault "Ring"))
                    , ringCell [ HtmlAttrs.class "text-right font-mono" ] (text (orbitKm diameter ring.orbit))
                    , ringCell [ HtmlAttrs.class "font-mono" ] (text ("Ring, span " ++ formatOrbit ring.span))
                    ]
              ]
            )

        bodiesTable : Maybe Float -> List MoonRow -> List RingData -> Html msg
        bodiesTable diameter moons rings =
            Html.div
                [ HtmlAttrs.style "display" "grid"
                , HtmlAttrs.class "analysis-moon-table"
                , HtmlAttrs.style "grid-template-columns" "minmax(0, 1fr) max-content minmax(120px, 1fr)"
                , width fill
                ]
                (headerCell [] "Name"
                    :: headerCell [ HtmlAttrs.class "text-right" ] "Orbit (km)"
                    :: headerCell [] "UWP"
                    :: (List.map (moonRow diameter) moons
                            ++ List.map (ringRow diameter) rings
                            |> List.sortBy Tuple.first
                            |> List.concatMap Tuple.second
                       )
                )

        mutedText str =
            el [ HtmlAttrs.style "font-size" "13px", fontVar "--color-fg-muted" ] (text str)
    in
    column [ width fill, HtmlAttrs.class "analysis-moons" ]
        [ checkboxRow
        , case moonsTabConfig.page of
            NotAsked ->
                mutedText "Select this tab to load moons."

            Loading ->
                mutedText "Loading moons…"

            Failure _ ->
                mutedText "Could not load moons."

            Success page ->
                if List.isEmpty page.moons && List.isEmpty page.rings then
                    mutedText "No moons recorded."

                else
                    column [ width fill ]
                        [ bodiesTable page.parentDiameterKm page.moons page.rings
                        , viewPager page.page page.pages moonsTabConfig.onSetPage
                        ]
        ]


viewPlanetoidsTab : PlanetoidsTabConfig msg -> Html msg
viewPlanetoidsTab planetoidsTabConfig =
    let
        checkboxRow =
            viewSignificantToggle planetoidsTabConfig.significantOnly planetoidsTabConfig.onToggleSignificant

        headerCell alignAttrs label =
            el
                ([ HtmlAttrs.style "font-size" "11px"
                 , HtmlAttrs.class "font-bold"
                 , fontVar "--color-fg-muted"
                 , paddingEach { left = 8, right = 8, top = 0, bottom = 6 }
                 , HtmlAttrs.class "border-b"
                 , outlineBorder
                 , HtmlAttrs.style "white-space" "nowrap"
                 ]
                    ++ alignAttrs
                )
                (text label)

        bodyCell planetoidId alignAttrs content =
            el
                ([ HtmlAttrs.style "font-size" "13px"
                 , paddingEach { left = 8, right = 8, top = 6, bottom = 6 }
                 , pointerCursor
                 , Html.Events.onClick (planetoidsTabConfig.onSelectPlanetoid planetoidId)
                 ]
                    ++ alignAttrs
                )
                content

        sophontIcons pdata =
            Html.span []
                ((if pdata.nativeSophont then
                    [ Html.i [ HtmlAttrs.class "fa-regular fa-user-alien", HtmlAttrs.title "Native sophont" ] [] ]

                  else
                    []
                 )
                    ++ (if pdata.extinctSophont then
                            [ Html.i [ HtmlAttrs.class "fa-kit fa-light-user-alien-slash", HtmlAttrs.title "Extinct sophont" ] [] ]

                        else
                            []
                       )
                )

        planetoidsTable : List PlanetoidRow -> Html msg
        planetoidsTable planetoids =
            Html.div
                [ HtmlAttrs.style "display" "grid"
                , HtmlAttrs.style "grid-template-columns" "60px 1fr 80px 60px 2fr"
                , width fill
                ]
                (headerCell [] "Size"
                    :: headerCell [] "Orbit Sequence"
                    :: headerCell [ HtmlAttrs.class "text-right" ] "AU"
                    :: headerCell [] ""
                    :: headerCell [] "UWP"
                    :: (planetoids
                            |> List.concatMap
                                (\planetoid ->
                                    [ bodyCell planetoid.id [ HtmlAttrs.class "font-mono" ] (text planetoid.size)
                                    , bodyCell planetoid.id [] (text planetoid.orbitSequence)
                                    , bodyCell planetoid.id [ HtmlAttrs.class "text-right font-mono" ] (text (Round.round 2 planetoid.au))
                                    , bodyCell planetoid.id [] (sophontIcons planetoid)
                                    , bodyCell planetoid.id [ HtmlAttrs.class "font-mono" ] (text (Maybe.withDefault "" planetoid.uwp))
                                    ]
                                )
                       )
                )

        mutedText str =
            el [ HtmlAttrs.style "font-size" "13px", fontVar "--color-fg-muted" ] (text str)
    in
    column [ width fill ]
        [ checkboxRow
        , case planetoidsTabConfig.page of
            NotAsked ->
                mutedText "Select this tab to load planetoids."

            Loading ->
                mutedText "Loading planetoids…"

            Failure _ ->
                mutedText "Could not load planetoids."

            Success page ->
                if List.isEmpty page.planetoids then
                    mutedText "No significant bodies recorded."

                else
                    column [ width fill ]
                        [ el [ HtmlAttrs.style "font-size" "13px", fontVar "--color-fg-muted", paddingEach { zeroEach | bottom = 8 } ]
                            (text ("Planetoids: " ++ String.fromInt page.count))
                        , planetoidsTable page.planetoids
                        , viewPager page.page page.pages planetoidsTabConfig.onSetPage
                        ]
        ]


viewPagerPill : List (Html.Attribute msg) -> String -> Html msg
viewPagerPill attrs label =
    el
        ([ paddingXY 12 8
         , HtmlAttrs.class "rounded-lg border"
         , HtmlAttrs.style "font-size" "13px"
         , HtmlAttrs.class "font-medium text-center"
         , HtmlAttrs.style "min-width" "34px"
         ]
            ++ attrs
        )
        (text label)


viewPagerArrow : Bool -> String -> msg -> Html msg
viewPagerArrow enabled label msg =
    if enabled then
        viewPagerPill
            [ bgVar "--color-panel-muted"
            , fontVar "--color-fg-bright"
            , outlineBorder
            , pointerCursor
            , Html.Events.onClick msg
            ]
            label

    else
        viewPagerPill
            [ bgVar "--color-panel-muted"
            , fontVar "--color-fg-muted"
            , outlineBorder
            , HtmlAttrs.style "opacity" "0.6"
            , HtmlAttrs.style "cursor" "not-allowed"
            ]
            label


viewPager : Int -> Int -> (Int -> msg) -> Html msg
viewPager page pages onSetPage =
    row
        [ centerSelf, spacing 8, paddingEach { zeroEach | top = 16 } ]
        [ viewPagerArrow (page > 1) "‹" (onSetPage (page - 1))
        , viewPagerPill [ bgVar "--color-panel-muted", fontVar "--color-fg-bright", outlineBorder ] ("Page " ++ String.fromInt page ++ " of " ++ String.fromInt pages)
        , viewPagerArrow (page < pages) "›" (onSetPage (page + 1))
        ]


viewMapTab : Maybe String -> Html msg
viewMapTab maybeUrl =
    case maybeUrl of
        Just url ->
            Html.div
                [ HtmlAttrs.style "width" "100%"
                , HtmlAttrs.style "white-space" "normal"
                , HtmlAttrs.class "flex justify-center"
                ]
                [ Html.img
                    [ HtmlAttrs.src url
                    , HtmlAttrs.alt "World map"
                    , HtmlAttrs.class "block max-w-full h-auto"
                    , HtmlAttrs.style "max-height" "calc(92vh - 170px)"
                    , HtmlAttrs.style "object-fit" "contain"
                    ]
                    []
                ]

        Nothing ->
            Html.div
                [ HtmlAttrs.style "width" "100%"
                , HtmlAttrs.style "white-space" "normal"
                , HtmlAttrs.style "color" "var(--color-fg-muted)"
                , HtmlAttrs.style "font-size" "13px"
                ]
                [ Html.text "No map has been generated for this world." ]


viewCitiesTab : CitiesTabConfig msg -> Html msg
viewCitiesTab citiesTabConfig =
    let
        headerCell alignAttrs label =
            el
                ([ HtmlAttrs.style "font-size" "11px"
                 , HtmlAttrs.class "font-bold"
                 , fontVar "--color-fg-muted"
                 , paddingEach { left = 8, right = 8, top = 0, bottom = 6 }
                 , HtmlAttrs.class "border-b"
                 , outlineBorder
                 , HtmlAttrs.style "white-space" "nowrap"
                 ]
                    ++ alignAttrs
                )
                (text label)

        bodyCell alignAttrs content =
            el
                ([ HtmlAttrs.style "font-size" "13px"
                 , paddingEach { left = 8, right = 8, top = 6, bottom = 6 }
                 ]
                    ++ alignAttrs
                )
                content

        citiesTable cities =
            Html.div
                [ HtmlAttrs.style "display" "grid"
                , HtmlAttrs.class "analysis-city-table"
                , HtmlAttrs.style "grid-template-columns" "2fr 2fr 1fr 110px"
                , width fill
                ]
                (headerCell [] "Name"
                    :: headerCell [] "Type"
                    :: headerCell [] "Capital"
                    :: headerCell [ HtmlAttrs.class "text-right" ] "Population"
                    :: (cities
                            |> List.concatMap
                                (\city ->
                                    let
                                        typeText =
                                            case city.typeLabel of
                                                Just "Standard" ->
                                                    "Standard"

                                                Just other ->
                                                    other

                                                Nothing ->
                                                    ""
                                    in
                                    [ Html.div [ HtmlAttrs.class "analysis-city-row" ]
                                        [ bodyCell [] (text city.name)
                                        , bodyCell []
                                            (text
                                                (if typeText == "" then
                                                    "—"

                                                 else
                                                    typeText
                                                )
                                            )
                                        , bodyCell [] (text (Maybe.withDefault "—" city.capitalLabel))
                                        , bodyCell
                                            [ HtmlAttrs.class "text-right font-mono" ]
                                            (text (format { usLocale | decimals = Exact 0 } (toFloat city.population)))
                                        ]
                                    ]
                                )
                       )
                )

        mutedText str =
            el [ HtmlAttrs.style "font-size" "13px", fontVar "--color-fg-muted" ] (text str)
    in
    column [ width fill ]
        [ case citiesTabConfig.page of
            NotAsked ->
                mutedText "Select this tab to load cities."

            Loading ->
                mutedText "Loading cities…"

            Failure _ ->
                mutedText "Could not load cities."

            Success page ->
                if List.isEmpty page.cities then
                    mutedText "No cities recorded."

                else
                    column [ width fill ]
                        [ citiesTable page.cities
                        , viewPager page.page page.pages citiesTabConfig.onSetPage
                        ]
        ]


viewPlanetoidBeltAnalysisDetail : (Sophont -> msg) -> Int -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> AnalyisDetailPlanetoidBeltData -> Html msg
viewPlanetoidBeltAnalysisDetail onSophont timeChars activeTab setTab isReferee onSelectObject planetoidsTabConfig citiesTabConfig data =
    let
        pd =
            data.planet

        firstTabIndex =
            case safeTab of
                "starport" ->
                    81

                "physical" ->
                    9

                "atmo" ->
                    22

                "hydro" ->
                    28

                "pop" ->
                    31

                "gov" ->
                    49

                "law" ->
                    57

                "tech" ->
                    68

                _ ->
                    0

        tabOffset =
            Array.get firstTabIndex counts |> Maybe.withDefault 0

        show index str =
            let
                offset =
                    timeChars - ((Array.get index counts |> Maybe.withDefault 0) - tabOffset)
            in
            if timeChars < 0 then
                ""

            else
                String.left offset str

        cultureLabels =
            let
                ls =
                    List.map .label pd.cultureTrait
            in
            ls ++ List.repeat (max 0 (8 - List.length ls)) ""

        strings =
            -- 0–6: orbital tab
            [ pd.orbital.orbit
            , pd.physical.au
            , pd.orbital.effectiveHZCODeviation
            , pd.physical.period
            , pd.orbital.retrograde
            , pd.physical.inclination
            , pd.physical.eccentricity

            -- 7–8: orbital tab (periapsis/apoapsis)
            , pd.physical.periapsis
            , pd.physical.apoapsis

            -- 9–21: physical tab (belt composition replaces planet physical; padded to 13 slots
            -- to match viewPlanetoidAnalysisDetail's physical tab width)
            , data.composition.mType
            , data.composition.sType
            , data.composition.cType
            , data.composition.oType
            , data.belt.resourceRating
            , data.belt.bulk
            , data.belt.span
            , ""
            , ""
            , ""
            , ""
            , ""
            , ""

            -- 22–27: atmo tab
            , pd.atmosphere.type_
            , pd.atmosphere.bar
            , pd.atmosphere.hazardCode
            , pd.atmosphere.taint.subtype
            , pd.atmosphere.taint.severity
            , pd.atmosphere.taint.persistence

            -- 28–30: hydro tab
            , pd.hydrographics.percentage
            , pd.hydrographics.liquid
            , pd.hydrographics.surfaceDistribution

            -- 31–40: pop tab
            , pd.social.population
            , pd.social.concentrationRating |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , pd.social.urbanizationPercentage |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , pd.social.majorCities |> Maybe.map String.fromInt |> Maybe.withDefault ""
            , pd.life.biomass
            , pd.life.biocomplexity
            , pd.life.biodiversity
            , pd.life.compatibility
            , pd.life.habitability
            , pd.life.sophonts
            ]
                -- 41–48: culture (8 fixed slots)
                ++ cultureLabels
                -- 49–56: gov tab
                ++ [ pd.social.government
                   , pd.government.type_
                   , pd.government.description
                   , pd.government.judicial
                   , pd.government.executive
                   , pd.government.legislative
                   , pd.government.authority
                   , pd.government.centralisation
                   ]
                -- 57–67: law tab
                ++ [ pd.social.lawLevel
                   , pd.lawSubClassifications.weaponsAndArmour
                   , pd.lawSubClassifications.criminalLaw
                   , pd.lawSubClassifications.economicLaw
                   , pd.lawSubClassifications.privateLaw
                   , pd.lawSubClassifications.personalRights
                   , pd.lawCharacteristics.uniformity
                   , pd.lawCharacteristics.judicialSystem
                   , pd.lawCharacteristics.deathPenalty
                   , pd.lawCharacteristics.presumedInnocence
                   , pd.lawCharacteristics.econometricInfractionsAdministrative
                   ]
                -- 68–80: tech tab
                ++ [ pd.social.techLevel
                   , pd.techDetail.descriptor
                   , pd.techDetail.energy
                   , pd.techDetail.electronics
                   , pd.techDetail.manufacturing
                   , pd.techDetail.medical
                   , pd.techDetail.environmental
                   , pd.techDetail.land
                   , pd.techDetail.sea
                   , pd.techDetail.air
                   , pd.techDetail.space
                   , pd.techDetail.personalMilitary
                   , pd.techDetail.heavyMilitary
                   ]
                -- 81–86: starport tab
                ++ [ pd.starport.code
                   , pd.starport.quality
                   , pd.starport.fuel
                   , pd.starport.facilities
                   , starportCredits pd.starport.berthingCost
                   , starportFuelCostString pd.starport.refinedFuelCost pd.starport.unrefinedFuelCost
                   ]
                -- starport capacity rows follow the starport tab, when the world has them
                ++ List.map Tuple.second (starportCapacityRows pd.starport.starportCapacity)

        counts =
            List.Extra.scanl (\word total -> total + (floor <| sqrt <| toFloat <| String.length word)) 0 strings
                |> Array.fromList

        uc i =
            let
                s =
                    String.slice i (i + 1) pd.uwp
            in
            if String.isEmpty s then
                "⊕"

            else
                s

        tabs =
            [ { id = "orbital", label = "Orbital", code = "⊕" }
            , { id = "starport", label = "Starport", code = uc 0 }
            , { id = "physical", label = "Physical", code = uc 1 }
            , { id = "atmo", label = "Atmo", code = uc 2 }
            , { id = "hydro", label = "Hydro", code = uc 3 }
            , { id = "pop", label = "Pop", code = uc 4 }
            , { id = "gov", label = "Gov", code = uc 5 }
            , { id = "law", label = "Law", code = uc 6 }
            , { id = "-", label = "", code = "–" }
            , { id = "tech", label = "Tech", code = uc 8 }
            , { id = "planetoids", label = "Planetoids (" ++ String.fromInt data.planetoidCount ++ ")", code = "svg:belt" }
            , { id = "cities", label = "Cities (" ++ String.fromInt pd.cityCount ++ ")", code = "fa:fa-regular fa-city" }
            , { id = "notes", label = "Notes", code = "fa:fa-regular fa-note-sticky" }
            ]

        safeTab =
            if List.any (\t -> t.id == activeTab && t.id /= "-") tabs then
                activeTab

            else
                "orbital"

        tabContent =
            case safeTab of
                "planetoids" ->
                    viewPlanetoidsTab planetoidsTabConfig

                "cities" ->
                    viewCitiesTab citiesTabConfig

                "notes" ->
                    Records.viewForReferee isReferee (Records.withTags (Just []) pd.records)

                "starport" ->
                    column groupAttrs
                        ([ textDisplay "Starport Class" <| show 81 pd.starport.code
                        , textDisplay "Quality" <| show 82 pd.starport.quality
                        , if pd.starport.facilities /= "None" then
                            textDisplay "Facilities" <| show 84 pd.starport.facilities

                          else
                            none
                        , textDisplay "Berthing" <| show 85 (starportCredits pd.starport.berthingCost)
                        , textDisplayAttrs "Fuel Cost"
                            (show 86 (starportFuelCostString pd.starport.refinedFuelCost pd.starport.unrefinedFuelCost))
                            [ HtmlAttrs.title (starportFuelCostTooltip pd.starport.refinedFuelCost pd.starport.unrefinedFuelCost), HtmlAttrs.style "cursor" "help" ]
                         ]
                            ++ starportCapacityDisplay show 87 pd.starport.starportCapacity
                        )

                "physical" ->
                    column [ width fill ]
                        [ viewSectionHeader "Belt Composition"
                        , column groupAttrs
                            [ textDisplay "Metallic" <| show 9 data.composition.mType
                            , textDisplay "Stony" <| show 10 data.composition.sType
                            , textDisplay "Carbonaceous" <| show 11 data.composition.cType
                            , textDisplay "Other" <| show 12 data.composition.oType
                            ]
                        , viewSectionHeader "Belt Data"
                        , column groupAttrs
                            [ textDisplay "Resource Rating" <| show 13 data.belt.resourceRating
                            , textDisplay "Bulk" <| show 14 data.belt.bulk
                            , textDisplay "Span" <| show 15 data.belt.span
                            ]
                        ]

                "atmo" ->
                    column groupAttrs
                        [ textDisplay "Type" <| show 22 pd.atmosphere.type_
                        , textDisplay "BAR" <| show 23 pd.atmosphere.bar
                        , textDisplay "Hazard Code" <| show 24 pd.atmosphere.hazardCode
                        , row [ width fill ]
                            [ el
                                [ fontVar "--color-fg-muted"
                                , HtmlAttrs.class "font-bold"
                                , HtmlAttrs.style "font-size" "14px"
                                , alignTop
                                , width (px 50)
                                , paddingEach <| { zeroEach | top = 5 }
                                ]
                              <|
                                text "Taint"
                            , narrowDisplayGrid <|
                                List.concat
                                    [ taintTextDisplay "Subtype" <| show 25 pd.atmosphere.taint.subtype
                                    , taintTextDisplay "Severity" <| show 26 pd.atmosphere.taint.severity
                                    , taintTextDisplay "Persistence" <| show 27 pd.atmosphere.taint.persistence
                                    ]
                            ]
                        ]

                "hydro" ->
                    column groupAttrs
                        [ textDisplay "Percentage" <| show 28 pd.hydrographics.percentage
                        , if pd.hydrographics.liquid /= "" then
                            textDisplay "Liquid" <| show 29 pd.hydrographics.liquid

                          else
                            none
                        , textDisplay "Surface Distribution" <| show 30 pd.hydrographics.surfaceDistribution
                        , if pd.hydrographics.geography /= "" then
                            -- shares the distribution's reveal slot so the later slot indices stay put
                            textDisplay "Geography" <| show 30 pd.hydrographics.geography

                          else
                            none
                        ]

                "pop" ->
                    let
                        cultureRow1 =
                            List.take 4 pd.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (41 + i) ct.label /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )

                        cultureRow2 =
                            List.drop 4 pd.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (45 + i) ct.label /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )
                    in
                    column [ width fill ]
                        [ viewSectionHeader "Population"
                        , column groupAttrs
                            [ textDisplay "Population" <| show 31 pd.social.population
                            , textDisplay "Concentration Rating"
                                (let
                                    s =
                                        show 32 (pd.social.concentrationRating |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if pd.social.concentrationRating == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Urbanisation %"
                                (let
                                    s =
                                        show 33 (pd.social.urbanizationPercentage |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if pd.social.urbanizationPercentage == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Urban Population"
                                (let
                                    s =
                                        show 33 (pd.social.urbanPopulation |> Maybe.map formatPopulation |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if pd.social.urbanPopulation == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            , textDisplay "Major Cities"
                                (let
                                    s =
                                        show 34 (pd.social.majorCities |> Maybe.map String.fromInt |> Maybe.withDefault "")
                                 in
                                 if s == "" then
                                    if pd.social.majorCities == Nothing then
                                        "—"

                                    else
                                        ""

                                 else
                                    s
                                )
                            ]
                        , viewSectionHeader "Life"
                        , column groupAttrs
                            [ textDisplay "Biomass" <| show 35 pd.life.biomass
                            , textDisplay "Biocomplexity" <| show 36 pd.life.biocomplexity
                            , textDisplay "Biodiversity" <| show 37 pd.life.biodiversity
                            , textDisplay "Compatibility" <| show 38 pd.life.compatibility
                            , textDisplay "Habitability" <| show 39 pd.life.habitability
                            , textDisplay "Sophonts" <| show 40 pd.life.sophonts
                            , sophontDisplay onSophont pd.life.sophont
                            ]
                        , if isReferee && not (List.isEmpty pd.cultureTrait) then
                            column [ width fill ]
                                [ viewSectionHeader "Culture"
                                , column [ spacing 12, width fill, paddingEach { zeroEach | top = 8 } ]
                                    [ row [ spacing 16, width fill ] cultureRow1
                                    , row [ spacing 16, width fill ] cultureRow2
                                    ]
                                ]

                          else
                            none
                        ]

                "gov" ->
                    viewGovernmentDetail show pd

                "law" ->
                    viewLawLevelDetail show pd

                "tech" ->
                    viewTechLevelDetail show pd

                _ ->
                    column [ width fill ]
                        [ row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayNarrow "Orbit" <| show 0 pd.orbital.orbit
                                    , textDisplayNarrow "AU" <| show 1 pd.physical.au
                                    , textDisplayNarrow "HZCO Dev" <| show 2 pd.orbital.effectiveHZCODeviation
                                    , textDisplayNarrow "Period (yrs)" <| show 3 pd.physical.period
                                    , textDisplayNarrow "Retrograde" <| show 4 pd.orbital.retrograde
                                    , textDisplayNarrow "Inclination" <| show 5 pd.physical.inclination
                                    , textDisplayNarrow "Eccentricity" <| show 6 pd.physical.eccentricity
                                    , textDisplayNarrow "Periapsis" <| show 7 pd.physical.periapsis
                                    , textDisplayNarrow "Apoapsis" <| show 8 pd.physical.apoapsis
                                ]
                            ]
                        , viewJumpShadowTable pd.jumpShadowKm
                        ]
    in
    column [ width fill ]
        [ viewTabBar safeTab setTab tabs
        , el [ HtmlAttrs.class "analysis-tab-content", width fill ] tabContent
        ]
