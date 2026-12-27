module Traveller.AnalysisDetail exposing
    ( AnalyisDetailGasGiantData
    , AnalyisDetailPlanetoidBeltData
    , AnalyisDetailPlanetoidData
    , AnalyisDetailStarData
    , AnalysisDetail(..)
    , AnalysisDetailHeader
    , CitiesTabConfig
    , MoonsTabConfig
    , NationsTabConfig
    , PlanetoidsTabConfig
    , viewGasGiantAnalysisDetail
    , viewObjectAnalysisDetail
    , viewPlanetoidAnalysisDetail
    , viewPlanetoidBeltAnalysisDetail
    , detailTitle
    )

{-| Analysis detail views for stellar objects, with UWP-driven tab navigation.
-}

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
import Traveller.Factions as Factions
import Traveller.Nation exposing (Nation, NationsPage)
import Traveller.Records as Records exposing (Records)
import Traveller.Sophont as Sophont exposing (Sophont)
import Traveller.StarOrbitMap as StarOrbitMap
import Traveller.StarportCapacity as StarportCapacity exposing (StarportCapacity)
import Traveller.StellarObject exposing (MoonRow, MoonsPage, PlanetoidRow, PlanetoidsPage, RingData, StarData, StellarObject(..))
import Traveller.TravelCalculations as TravelCalc
import Traveller.Typewriter as Typewriter exposing (Reveal)


type alias AnalysisDetailHeader =
    { header : String
    }


type AnalysisDetail
    = AnalyisDetailTerrestialPlanet AnalysisDetailHeader AnalyisDetailPlanetoidData
    | AnalyisDetailPlanetoid AnalysisDetailHeader AnalyisDetailPlanetoidData
    | AnalyisDetailGasGiant AnalysisDetailHeader AnalyisDetailGasGiantData
    | AnalyisDetailPlanetoidBelt AnalysisDetailHeader AnalyisDetailPlanetoidBeltData
    | AnalyisDetailStar AnalysisDetailHeader AnalyisDetailStarData


{-| The heading of the detail.
-}
detailTitle : AnalysisDetail -> String
detailTitle detail =
    case detail of
        AnalyisDetailTerrestialPlanet { header } _ ->
            header

        AnalyisDetailPlanetoid { header } _ ->
            header

        AnalyisDetailGasGiant { header } _ ->
            header

        AnalyisDetailPlanetoidBelt { header } _ ->
            header

        AnalyisDetailStar { header } _ ->
            header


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


type alias NationsTabConfig msg =
    { page : RemoteData Http.Error NationsPage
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
        , factions : List Factions.Faction
        , relationships : List ( String, String )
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
"Econometric Infractions Admin."). Deliberately _not_ `nowrap` — a fixed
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
have no capacity data yet. Each row reveals under its label as key; see
`starportFields`.
-}
starportCapacityDisplay : Reveal -> Maybe StarportCapacity -> List (Html msg)
starportCapacityDisplay show maybeCapacity =
    starportCapacityRows maybeCapacity
        |> List.map (\( lbl, _ ) -> textDisplay lbl (show lbl))


{-| Typewriter fields for the tabs that planets and planetoid belts share, in
the order they type out. Keys match the `show` calls in the tab views.
-}
orbitalFields : AnalyisDetailPlanetoidData -> List ( String, String )
orbitalFields data =
    [ ( "orbit", data.orbital.orbit )
    , ( "au", data.physical.au )
    , ( "effectiveHZCODeviation", data.orbital.effectiveHZCODeviation )
    , ( "period", data.physical.period )
    , ( "retrograde", data.orbital.retrograde )
    , ( "inclination", data.physical.inclination )
    , ( "eccentricity", data.physical.eccentricity )
    , ( "periapsis", data.physical.periapsis )
    , ( "apoapsis", data.physical.apoapsis )
    , ( "tidalLock", data.orbital.tidalLock )
    , ( "siderealDay", data.orbital.siderealDay )
    , ( "twilightZone", data.orbital.twilightZone )
    ]


{-| Starport rows, then any capacity rows keyed by their label.
-}
starportFields : AnalyisDetailPlanetoidData -> List ( String, String )
starportFields data =
    [ ( "code", data.starport.code )
    , ( "quality", data.starport.quality )
    , ( "facilities", data.starport.facilities )
    , ( "berthingCost", starportCredits data.starport.berthingCost )
    , ( "refinedFuelCost", starportFuelCostString data.starport.refinedFuelCost data.starport.unrefinedFuelCost )
    ]
        ++ starportCapacityRows data.starport.starportCapacity


atmosphereFields : AnalyisDetailPlanetoidData -> List ( String, String )
atmosphereFields data =
    [ ( "type_", data.atmosphere.type_ )
    , ( "bar", data.atmosphere.bar )
    , ( "hazardCode", data.atmosphere.hazardCode )
    , ( "subtype", data.atmosphere.taint.subtype )
    , ( "severity", data.atmosphere.taint.severity )
    , ( "persistence", data.atmosphere.taint.persistence )
    ]


hydrographicsFields : AnalyisDetailPlanetoidData -> List ( String, String )
hydrographicsFields data =
    [ ( "percentage", data.hydrographics.percentage )
    , ( "liquid", data.hydrographics.liquid )
    , ( "surfaceDistribution", data.hydrographics.surfaceDistribution )
    , ( "geography", data.hydrographics.geography )
    ]


populationFields : AnalyisDetailPlanetoidData -> List ( String, String )
populationFields data =
    [ ( "population", data.social.population )
    , ( "concentrationRating", data.social.concentrationRating |> Maybe.map String.fromInt |> Maybe.withDefault "" )
    , ( "urbanizationPercentage", data.social.urbanizationPercentage |> Maybe.map String.fromInt |> Maybe.withDefault "" )
    , ( "urbanPopulation", data.social.urbanPopulation |> Maybe.map formatPopulation |> Maybe.withDefault "" )
    , ( "majorCities", data.social.majorCities |> Maybe.map String.fromInt |> Maybe.withDefault "" )
    , ( "biomass", data.life.biomass )
    , ( "biocomplexity", data.life.biocomplexity )
    , ( "biodiversity", data.life.biodiversity )
    , ( "compatibility", data.life.compatibility )
    , ( "habitability", data.life.habitability )
    , ( "sophonts", data.life.sophonts )
    ]
        ++ List.indexedMap (\i ct -> ( cultureKey i, ct.label )) data.cultureTrait


cultureKey : Int -> String
cultureKey i =
    "culture" ++ String.fromInt i


{-| The cells of the factions table, row by row, for the typewriter. `viewFactionsTable` reads them by the same keys.
-}
factionFields : List Factions.Faction -> List ( String, String )
factionFields =
    List.concatMap
        (\faction ->
            List.map (Tuple.mapFirst (factionKey faction))
                [ ( "name", faction.heading )
                , ( "govCode", faction.codes.government )
                , ( "govType", faction.governmentType )
                , ( "law", faction.codes.lawLevel )
                , ( "tech", faction.codes.techLevel )
                , ( "nations", faction.nationCount )
                , ( "population", faction.populationCount )
                , ( "share", factionShare faction )
                ]
        )


factionKey : Factions.Faction -> String -> String
factionKey faction cell =
    "faction-" ++ faction.designation ++ "-" ++ cell


{-| The share after a faction's population, such as " · 64.8%", or nothing when it has none.
-}
factionShare : Factions.Faction -> String
factionShare faction =
    if faction.share == "—" then
        ""

    else
        " · " ++ faction.share


{-| A table cell's text typed so far, followed by the rest of it hidden, so the column is as wide as the whole text from
the start and the table does not reflow as it types.
-}
typed : Reveal -> String -> String -> List (Html msg)
typed show key full =
    let
        shown =
            show key

        rest =
            String.dropLeft (String.length shown) full
    in
    if String.isEmpty rest then
        [ text shown ]

    else
        [ text shown, Html.span [ HtmlAttrs.class "typewriter-rest" ] [ text rest ] ]


{-| A code pill that types like the text around it, hidden until its code starts to show.
-}
typedCode : Reveal -> String -> String -> Html msg
typedCode show key full =
    Html.span
        (HtmlAttrs.class "code"
            :: (if String.isEmpty (show key) then
                    [ HtmlAttrs.class "typewriter-pending" ]

                else
                    []
               )
        )
        (typed show key full)


{-| The starport marker once the name before it has typed out; until then it holds its place, hidden.
-}
typedStarportMarker : Bool -> { a | hostsStarport : Bool } -> List (Html msg)
typedStarportMarker nameTyped host =
    if nameTyped then
        starportMarker host

    else
        [ Html.span [ HtmlAttrs.class "typewriter-pending" ] (starportMarker host) ]


relationshipFields : List ( String, String ) -> List ( String, String )
relationshipFields =
    List.map (\( profile, value ) -> ( "relationship-" ++ profile, value ))


{-| A world's government, or that of one of its factions.
-}
type alias HasGovernment a s g =
    { a
        | noGovernment : Bool
        , social : { s | government : String }
        , government :
            { g
                | description : String
                , judicial : String
                , executive : String
                , legislative : String
                , authority : String
                , centralisation : String
            }
    }


type alias HasLaw a s =
    { a
        | noLawLevel : Bool
        , social : { s | lawLevel : String }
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
    }


type alias HasTech a s =
    { a
        | noTechLevel : Bool
        , social : { s | techLevel : String }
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


governmentFields : HasGovernment a s g -> List ( String, String )
governmentFields data =
    [ ( "government", data.social.government )
    , ( "description", data.government.description )
    , ( "judicial", data.government.judicial )
    , ( "executive", data.government.executive )
    , ( "legislative", data.government.legislative )
    , ( "authority", data.government.authority )
    , ( "centralisation", data.government.centralisation )
    ]


lawFields : HasLaw a s -> List ( String, String )
lawFields data =
    [ ( "lawLevel", data.social.lawLevel )
    , ( "weaponsAndArmour", data.lawSubClassifications.weaponsAndArmour )
    , ( "criminalLaw", data.lawSubClassifications.criminalLaw )
    , ( "economicLaw", data.lawSubClassifications.economicLaw )
    , ( "privateLaw", data.lawSubClassifications.privateLaw )
    , ( "personalRights", data.lawSubClassifications.personalRights )
    , ( "uniformity", data.lawCharacteristics.uniformity )
    , ( "judicialSystem", data.lawCharacteristics.judicialSystem )
    , ( "deathPenalty", data.lawCharacteristics.deathPenalty )
    , ( "presumedInnocence", data.lawCharacteristics.presumedInnocence )
    , ( "econometricInfractionsAdministrative", data.lawCharacteristics.econometricInfractionsAdministrative )
    ]


{-| Tech level and descriptor, then the capabilities keyed by their label.
-}
techFields : HasTech a s -> List ( String, String )
techFields data =
    [ ( "techLevel", data.social.techLevel )
    , ( "descriptor", data.techDetail.descriptor )
    ]
        ++ techCapabilities data


techCapabilities : HasTech a s -> List ( String, String )
techCapabilities data =
    let
        td =
            data.techDetail
    in
    [ ( "Energy", td.energy )
    , ( "Electronics", td.electronics )
    , ( "Manufacturing", td.manufacturing )
    , ( "Medical", td.medical )
    , ( "Environmental", td.environmental )
    , ( "Land Transport", td.land )
    , ( "Water Transport", td.sea )
    , ( "Air Transport", td.air )
    , ( "Space Transport", td.space )
    , ( "Personal Military", td.personalMilitary )
    , ( "Heavy Military", td.heavyMilitary )
    ]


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
its own.
-}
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


{-| Main view for object analysis detail overlay. `recordId` is of the object whose tags the referee may edit here, if any;
without it a referee only sees the tags.
-}
viewObjectAnalysisDetail : (Sophont -> msg) -> Int -> msg -> msg -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> NationsTabConfig msg -> Int -> StarOrbitMap.ResizeConfig msg -> Maybe Int -> AnalysisDetail -> Html msg
viewObjectAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig nationsTabConfig zIndex starMapResizeConfig recordId data =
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
            viewNonStarAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig nationsTabConfig zIndex recordId data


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


viewNonStarAnalysisDetail : (Sophont -> msg) -> Int -> msg -> msg -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> NationsTabConfig msg -> Int -> Maybe Int -> AnalysisDetail -> Html msg
viewNonStarAnalysisDetail onSophont timeChars closeMsg noOpMsg activeTab setTab isReferee onSelectObject moonsTabConfig planetoidsTabConfig citiesTabConfig nationsTabConfig zIndex recordId data =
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
                                if List.isEmpty records.tags then
                                    none

                                else
                                    el [ width fill, HtmlAttrs.style "margin-top" "20px" ] (Records.viewTags records)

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
                    , profileLayout (viewPlanetaryProfile onSophont sharedPData) sharedPData.records (withFaction timeChars activeTab setTab isReferee nationsTabConfig sharedPData (viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee True onSelectObject moonsTabConfig citiesTabConfig sharedPData))
                    , planetaryModalWidth
                    )

                AnalyisDetailPlanetoid detailHeader sharedPData ->
                    ( detailHeader.header
                    , profileLayout (viewPlanetaryProfile onSophont sharedPData) sharedPData.records (withFaction timeChars activeTab setTab isReferee nationsTabConfig sharedPData (viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee False onSelectObject moonsTabConfig citiesTabConfig sharedPData))
                    , planetaryModalWidth
                    )

                AnalyisDetailGasGiant detailHeader sharedGGData ->
                    ( detailHeader.header
                    , profileLayout (viewGasGiantProfile sharedGGData) sharedGGData.records (viewGasGiantAnalysisDetail timeChars activeTab setTab isReferee onSelectObject moonsTabConfig sharedGGData)
                    , 900
                    )

                AnalyisDetailPlanetoidBelt detailHeader sharePBData ->
                    ( detailHeader.header
                    , profileLayout (viewBeltProfile sharePBData) sharePBData.planet.records (withFaction timeChars activeTab setTab isReferee nationsTabConfig sharePBData.planet (viewPlanetoidBeltAnalysisDetail onSophont timeChars activeTab setTab isReferee onSelectObject planetoidsTabConfig citiesTabConfig sharePBData))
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


{-| The government of a world, then its factions when it is balkanised.
-}
viewWorldGovernment : Int -> (String -> msg) -> AnalyisDetailPlanetoidData -> Html msg
viewWorldGovernment timeChars setTab data =
    let
        relationships =
            data.government.relationships

        show =
            Typewriter.reveal timeChars (governmentFields data ++ factionFields data.government.factions ++ relationshipFields relationships)
    in
    column [ width fill ]
        [ viewGovernmentDetail show data
        , if data.noGovernment || List.isEmpty data.government.factions then
            none

          else
            column [ width fill ]
                [ viewSectionHeader "Factions"
                , viewFactionsTable show setTab data.government.factions
                ]
        , if data.noGovernment || List.isEmpty relationships then
            none

          else
            column [ width fill ]
                [ viewSectionHeader "Relationships"
                , column groupAttrs
                    (List.map (\( profile, _ ) -> textDisplay profile <| show ("relationship-" ++ profile)) relationships)
                ]
        ]


viewFactionsTable : Reveal -> (String -> msg) -> List Factions.Faction -> Html msg
viewFactionsTable show setTab factions =
    let
        number =
            HtmlAttrs.class "text-right"

        header attrs label =
            Html.th (HtmlAttrs.attribute "scope" "col" :: attrs) [ text label ]

        factionRow faction =
            let
                open =
                    setTab (Factions.tabId faction "gov")

                key =
                    factionKey faction

                typedCell attrs cellName full =
                    Html.td attrs (typed show (key cellName) full)
            in
            Html.tr [ Html.Events.onClick open ]
                [ Html.td [ HtmlAttrs.class "whitespace-nowrap" ]
                    (Html.button
                        [ HtmlAttrs.type_ "button"
                        , Html.Events.stopPropagationOn "click" (Json.Decode.succeed ( open, True ))
                        ]
                        (typed show (key "name") faction.heading)
                        :: typedStarportMarker (show (key "name") == faction.heading) faction
                    )
                , Html.td [ HtmlAttrs.class "whitespace-nowrap" ]
                    (typedCode show (key "govCode") faction.codes.government
                        :: typed show (key "govType") faction.governmentType
                    )
                , typedCell [ number ] "law" faction.codes.lawLevel
                , typedCell [ number ] "tech" faction.codes.techLevel
                , typedCell [ number ] "nations" faction.nationCount
                , Html.td [ number ]
                    (typed show (key "population") faction.populationCount
                        ++ [ Html.span [ HtmlAttrs.class "share" ] (typed show (key "share") (factionShare faction)) ]
                    )
                ]
    in
    Html.div [ HtmlAttrs.class "analysis-factions" ]
        [ Html.table []
            [ Html.thead []
                [ Html.tr []
                    [ header [] "Faction"
                    , header [] "Government"
                    , header [ number ] "Law"
                    , header [ number ] "TL"
                    , header [ number ] "Nations"
                    , header [ number ] "Population"
                    ]
                ]
            , Html.tbody [] (List.map factionRow factions)
            ]
        ]


{-| A control tower after the name of the faction or nation that hosts the starport, as in the Rails tables.
-}
starportMarker : { a | hostsStarport : Bool } -> List (Html msg)
starportMarker host =
    if host.hostsStarport then
        [ Html.i
            [ HtmlAttrs.class "fa-regular fa-tower-control starport-marker"
            , HtmlAttrs.attribute "role" "img"
            , HtmlAttrs.attribute "aria-label" "Hosts the starport"
            , HtmlAttrs.title "Hosts the starport"
            ]
            []
        ]

    else
        []


{-| Shows a faction in place of the world's own tabs while one of its tabs is open.
-}
withFaction : Int -> String -> (String -> msg) -> Bool -> NationsTabConfig msg -> AnalyisDetailPlanetoidData -> Html msg -> Html msg
withFaction timeChars activeTab setTab isReferee nationsTabConfig data worldView =
    case Factions.selected activeTab data.government.factions of
        Just ( faction, section ) ->
            viewFactionDetail timeChars section setTab isReferee nationsTabConfig faction

        Nothing ->
            worldView


viewFactionDetail : Int -> String -> (String -> msg) -> Bool -> NationsTabConfig msg -> Factions.Faction -> Html msg
viewFactionDetail timeChars section setTab isReferee nationsTabConfig faction =
    let
        tab id label code =
            { id = Factions.tabId faction id, label = label, code = code }

        tabs =
            [ { id = "gov", label = "World", code = "fa:fa-regular fa-arrow-left" }
            , { id = "-", label = "", code = "–" }
            , tab "pop" "Pop" faction.codes.population
            , tab "gov" "Gov" faction.codes.government
            , tab "law" "Law" faction.codes.lawLevel
            , tab "tech" "Tech" faction.codes.techLevel
            , tab "nations" "Nations" faction.nationCount
            , tab "notes" "Notes" "fa:fa-regular fa-note-sticky"
            ]
    in
    column [ width fill ]
        [ viewTabBar (Factions.tabId faction section) setTab tabs
        , el [ HtmlAttrs.class "analysis-tab-content", width fill ]
            (column [ width fill ]
                [ viewSectionHeader faction.heading
                , case section of
                    "law" ->
                        viewLawLevelDetail timeChars faction

                    "tech" ->
                        viewTechLevelDetail timeChars faction

                    "notes" ->
                        Records.viewForReferee isReferee faction.records

                    "nations" ->
                        viewNationsTab timeChars nationsTabConfig faction

                    "pop" ->
                        viewFactionPopulation timeChars isReferee faction

                    _ ->
                        viewGovernmentDetail (Typewriter.reveal timeChars (governmentFields faction)) faction
                ]
            )
        ]


viewFactionPopulation : Int -> Bool -> Factions.Faction -> Html msg
viewFactionPopulation timeChars isReferee faction =
    let
        cityKey label =
            "city-" ++ label

        show =
            Typewriter.reveal timeChars
                (faction.populationRows ++ List.map (Tuple.mapFirst cityKey) faction.cities)

        gauge trait =
            viewCultureGauge
                { label = trait.label
                , value = trait.value
                , min = trait.min
                , max = trait.max
                , lowLabel = trait.lowLabel
                , highLabel = trait.highLabel
                , dm = trait.dm
                }
    in
    column [ width fill ]
        [ column groupAttrs (List.map (\( label, _ ) -> textDisplay label (show label)) faction.populationRows)
        , if List.isEmpty faction.cities then
            none

          else
            column [ width fill ]
                [ viewSectionHeader "Largest Cities"
                , column groupAttrs (List.map (\( label, _ ) -> textDisplay label (show (cityKey label))) faction.cities)
                ]
        , if isReferee && not (List.isEmpty faction.cultureTrait) then
            column [ width fill ]
                [ viewSectionHeader "Culture"
                , column [ spacing 12, width fill, paddingEach { zeroEach | top = 8 } ]
                    [ row [ spacing 16, width fill ] (List.map gauge (List.take 4 faction.cultureTrait))
                    , row [ spacing 16, width fill ] (List.map gauge (List.drop 4 faction.cultureTrait))
                    ]
                ]

          else
            none
        ]


viewGovernmentDetail : Reveal -> HasGovernment a s g -> Html msg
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
                [ textDisplay "Government" <| show "government"
                , if g.description /= "" then
                    textDisplay "Description" <| show "description"

                  else
                    none
                ]
            , if g.judicial /= "" || g.executive /= "" || g.legislative /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Structure"
                    , column groupAttrs
                        [ if g.judicial /= "" then
                            textDisplay "Judicial" <| show "judicial"

                          else
                            none
                        , if g.executive /= "" then
                            textDisplay "Executive" <| show "executive"

                          else
                            none
                        , if g.legislative /= "" then
                            textDisplay "Legislative" <| show "legislative"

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
                            textDisplay "Authority" <| show "authority"

                          else
                            none
                        , if g.centralisation /= "" then
                            textDisplay "Centralisation" <| show "centralisation"

                          else
                            none
                        ]
                    ]

              else
                none
            ]


viewLawLevelDetail : Int -> HasLaw a s -> Html msg
viewLawLevelDetail timeChars data =
    let
        show =
            Typewriter.reveal timeChars (lawFields data)
    in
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
                [ textDisplay "Law Level" <| show "lawLevel"
                ]
            , if sc.weaponsAndArmour /= "" || sc.criminalLaw /= "" || sc.economicLaw /= "" || sc.privateLaw /= "" || sc.personalRights /= "" then
                column [ width fill ]
                    [ viewSectionHeader "Sub-Classifications"
                    , column groupAttrs
                        [ if sc.weaponsAndArmour /= "" then
                            textDisplay "Weapons & Armour" <| show "weaponsAndArmour"

                          else
                            none
                        , if sc.criminalLaw /= "" then
                            textDisplay "Criminal Law" <| show "criminalLaw"

                          else
                            none
                        , if sc.economicLaw /= "" then
                            textDisplay "Economic Law" <| show "economicLaw"

                          else
                            none
                        , if sc.privateLaw /= "" then
                            textDisplay "Private Law" <| show "privateLaw"

                          else
                            none
                        , if sc.personalRights /= "" then
                            textDisplay "Personal Rights" <| show "personalRights"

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
                            textDisplay "Law Uniformity" <| show "uniformity"

                          else
                            none
                        , if ch.judicialSystem /= "" then
                            textDisplay "Judicial System" <| show "judicialSystem"

                          else
                            none
                        , if ch.deathPenalty /= "" then
                            textDisplay "Death Penalty" <| show "deathPenalty"

                          else
                            none
                        , if ch.presumedInnocence /= "" then
                            textDisplay "Presumed Innocence" <| show "presumedInnocence"

                          else
                            none
                        , if ch.econometricInfractionsAdministrative /= "" then
                            textDisplay "Econometric Infractions Admin." <| show "econometricInfractionsAdministrative"

                          else
                            none
                        ]
                    ]

              else
                none
            ]


viewTechLevelDetail : Int -> HasTech a s -> Html msg
viewTechLevelDetail timeChars data =
    let
        show =
            Typewriter.reveal timeChars (techFields data)
    in
    if data.noTechLevel then
        column [ width fill ] [ textDisplay "Tech Level" "No tech level (population 0)." ]

    else
        let
            td =
                data.techDetail

            capDefs =
                techCapabilities data

            hasCaps =
                List.any (\( _, raw ) -> raw /= "") capDefs
        in
        column [ width fill ]
            [ column groupAttrs
                [ textDisplay "Tech Level" <| show "techLevel"
                , if td.descriptor /= "" then
                    textDisplay "Descriptor" <| show "descriptor"

                  else
                    none
                ]
            , if hasCaps then
                column [ width fill ]
                    [ viewSectionHeader "Capabilities"
                    , column groupAttrs
                        (capDefs
                            |> List.filter (\( _, raw ) -> raw /= "")
                            |> List.map (\( lbl, _ ) -> textDisplay lbl (show lbl))
                        )
                    ]

              else
                none
            ]


viewPlanetoidAnalysisDetail : (Sophont -> msg) -> Int -> String -> (String -> msg) -> Bool -> Bool -> (StellarObject -> msg) -> MoonsTabConfig msg -> CitiesTabConfig msg -> AnalyisDetailPlanetoidData -> Html msg
viewPlanetoidAnalysisDetail onSophont timeChars activeTab setTab isReferee showMoonsTab onSelectObject moonsTabConfig citiesTabConfig data =
    let
        -- Each tab lists its fields in the order they type out; see Traveller.Typewriter.
        -- Gov, law and tech build their own in their view helpers.
        show =
            Typewriter.reveal timeChars <|
                case safeTab of
                    "starport" ->
                        starportFields data

                    "physical" ->
                        [ ( "sizeCode", data.physical.sizeCode )
                        , ( "diameter", data.physical.diameter )
                        , ( "mass", data.physical.mass )
                        , ( "density", data.physical.density )
                        , ( "gravity", data.physical.gravity )
                        , ( "currentTemperature", data.physical.currentTemperature |> Maybe.withDefault "" )
                        , ( "meanTemperature", data.physical.meanTemperature )
                        , ( "periapsisTemperature", data.physical.periapsisTemperature |> Maybe.withDefault "" )
                        , ( "apoapsisTemperature", data.physical.apoapsisTemperature |> Maybe.withDefault "" )
                        , ( "rotation", data.physical.rotation )
                        , ( "solarDay", data.physical.solarDay )
                        , ( "axialTilt", data.physical.axialTilt )
                        , ( "albedo", data.physical.albedo )
                        , ( "greenhouse", data.physical.greenhouse )
                        ]

                    "atmo" ->
                        atmosphereFields data

                    "hydro" ->
                        hydrographicsFields data

                    "pop" ->
                        populationFields data

                    _ ->
                        orbitalFields data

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
                        ([ textDisplay "Starport Class" <| show "code"
                         , textDisplay "Quality" <| show "quality"
                         , if data.starport.facilities /= "None" then
                            textDisplay "Facilities" <| show "facilities"

                           else
                            none
                         , textDisplay "Berthing" <| show "berthingCost"
                         , textDisplayAttrs "Fuel Cost"
                            (show "refinedFuelCost")
                            [ HtmlAttrs.title (starportFuelCostTooltip data.starport.refinedFuelCost data.starport.unrefinedFuelCost), HtmlAttrs.style "cursor" "help" ]
                         ]
                            ++ starportCapacityDisplay show data.starport.starportCapacity
                        )

                "physical" ->
                    column [ width fill ]
                        [ viewSectionHeader "Physical Data"
                        , row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayMedium ("Diameter (" ++ show "sizeCode" ++ ")") <| show "diameter"
                                    , textDisplayMedium "Mass" <|
                                        let
                                            m =
                                                show "mass"
                                        in
                                        if m == "—" || m == "" then
                                            m

                                        else
                                            m ++ " ☉"
                                    , textDisplayMedium "Density" <|
                                        let
                                            d =
                                                show "density"
                                        in
                                        if d == "—" || d == "" then
                                            d

                                        else
                                            d ++ " ☉"
                                    , textDisplayMedium "Gravity (G)" <| show "gravity"
                                    ]
                            ]
                        , viewSectionHeader "Environmental Data"
                        , row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ if data.physical.currentTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Current Temp" <| show "currentTemperature"
                                    , textDisplayNarrow "Temperature" <| show "meanTemperature"
                                    , if data.physical.periapsisTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Periapsis Temp" <| show "periapsisTemperature"
                                    , if data.physical.apoapsisTemperature == Nothing then
                                        []

                                      else
                                        textDisplayNarrow "Apoapsis Temp" <| show "apoapsisTemperature"
                                    , textDisplayNarrow "Rotation (sidereal)" <| show "rotation"
                                    , if data.physical.solarDay == "" then
                                        []

                                      else
                                        textDisplayNarrow "Solar Day" <| show "solarDay"
                                    , textDisplayNarrow "Axial Tilt" <| show "axialTilt"
                                    , textDisplayNarrow "Albedo" <| show "albedo"
                                    , textDisplayNarrow "Greenhouse" <| show "greenhouse"
                                    ]
                            ]
                        ]

                "atmo" ->
                    column groupAttrs
                        [ textDisplay "Type" <| show "type_"
                        , textDisplay "BAR" <| show "bar"
                        , textDisplay "Hazard Code" <| show "hazardCode"
                        , textDisplay "Taint Subtype" <| show "subtype"
                        , textDisplay "Taint Severity" <| show "severity"
                        , textDisplay "Taint Persistence" <| show "persistence"
                        ]

                "hydro" ->
                    column groupAttrs
                        [ textDisplay "Percentage" <| show "percentage"
                        , if data.hydrographics.liquid /= "" then
                            textDisplay "Liquid" <| show "liquid"

                          else
                            none
                        , textDisplay "Surface Distribution" <| show "surfaceDistribution"
                        , if data.hydrographics.geography /= "" then
                            -- shares the distribution's reveal slot so the later slot indices stay put
                            textDisplay "Geography" <| show "geography"

                          else
                            none
                        ]

                "pop" ->
                    let
                        cultureRow1 =
                            List.take 4 data.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (cultureKey i) /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )

                        cultureRow2 =
                            List.drop 4 data.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (cultureKey (4 + i)) /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )
                    in
                    column [ width fill ]
                        [ viewSectionHeader "Population"
                        , column groupAttrs
                            [ textDisplay "Population" <| show "population"
                            , textDisplay "Concentration Rating"
                                (let
                                    s =
                                        show "concentrationRating"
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
                                        show "urbanizationPercentage"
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
                                        show "urbanPopulation"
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
                                        show "majorCities"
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
                            [ textDisplay "Biomass" <| show "biomass"
                            , textDisplay "Biocomplexity" <| show "biocomplexity"
                            , textDisplay "Biodiversity" <| show "biodiversity"
                            , textDisplay "Compatibility" <| show "compatibility"
                            , textDisplay "Habitability" <| show "habitability"
                            , textDisplay "Sophonts" <| show "sophonts"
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
                    viewWorldGovernment timeChars setTab data

                "law" ->
                    viewLawLevelDetail timeChars data

                "tech" ->
                    viewTechLevelDetail timeChars data

                _ ->
                    column [ width fill ]
                        [ row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayNarrow "Orbit" <| show "orbit"
                                    , textDisplayNarrow "AU" <| show "au"
                                    , textDisplayNarrow "HZCO Dev" <| show "effectiveHZCODeviation"
                                    , textDisplayNarrow "Period (yrs)" <| show "period"
                                    , textDisplayNarrow "Retrograde" <| show "retrograde"
                                    , textDisplayNarrow "Inclination" <| show "inclination"
                                    , textDisplayNarrow "Eccentricity" <| show "eccentricity"
                                    , textDisplayNarrow "Periapsis" <| show "periapsis"
                                    , textDisplayNarrow "Apoapsis" <| show "apoapsis"
                                    , if data.orbital.tidalLock == "" then
                                        []

                                      else
                                        textDisplayNarrow "Tidal Effect" <| show "tidalLock"
                                    , if data.orbital.siderealDay == "" then
                                        []

                                      else
                                        textDisplayNarrow "Sidereal Day" <| show "siderealDay"
                                    , if data.orbital.twilightZone == "" then
                                        []

                                      else
                                        textDisplayNarrow "Twilight Zone" <| show "twilightZone"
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
        -- Each tab lists its fields in the order they type out; see Traveller.Typewriter.
        show =
            Typewriter.reveal timeChars <|
                case safeTab of
                    "physical" ->
                        [ ( "mass", data.physical.mass )
                        , ( "diameter", data.physical.diameter )
                        , ( "axialTilt", data.physical.axialTilt )
                        , ( "hasRing", data.physical.hasRing )
                        ]

                    _ ->
                        [ ( "au", data.physical.au )
                        , ( "period", data.physical.period )
                        , ( "inclination", data.physical.inclination )
                        , ( "eccentricity", data.physical.eccentricity )
                        , ( "periapsis", data.physical.periapsis )
                        , ( "apoapsis", data.physical.apoapsis )
                        ]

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
                                            show "mass"
                                    in
                                    if m == "—" || m == "" then
                                        m

                                    else
                                        m ++ " ☉"
                                , textDisplayMedium "Diameter (km)" <| show "diameter"
                                , textDisplayMedium "Axial Tilt" <| show "axialTilt"
                                ]
                        , narrowDisplayGrid (textDisplayNarrow "Rings" <| show "hasRing")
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
                                    [ textDisplayNarrow "AU" <| show "au"
                                    , textDisplayNarrow "Period (yrs)" <| show "period"
                                    , textDisplayNarrow "Inclination" <| show "inclination"
                                    , textDisplayNarrow "Eccentricity" <| show "eccentricity"
                                    , textDisplayNarrow "Periapsis" <| show "periapsis"
                                    , textDisplayNarrow "Apoapsis" <| show "apoapsis"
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

    in
    viewPagedTab "cities"
        citiesTabConfig.page
        (.cities >> List.isEmpty)
        (\page ->
            column [ width fill ]
                [ citiesTable page.cities
                , viewPager page.page page.pages citiesTabConfig.onSetPage
                ]
        )


{-| A tab listing records a page at a time from the API: says when the page is loading, failed or empty, and shows it
otherwise. `noun` is plural, such as "cities".
-}
viewPagedTab : String -> RemoteData Http.Error page -> (page -> Bool) -> (page -> Html msg) -> Html msg
viewPagedTab noun remotePage isEmpty viewPage =
    let
        mutedText str =
            el [ HtmlAttrs.style "font-size" "13px", fontVar "--color-fg-muted" ] (text str)
    in
    column [ width fill ]
        [ case remotePage of
            NotAsked ->
                mutedText ("Select this tab to load " ++ noun ++ ".")

            Loading ->
                mutedText ("Loading " ++ noun ++ "…")

            Failure _ ->
                mutedText ("Could not load " ++ noun ++ ".")

            Success page ->
                if isEmpty page then
                    mutedText ("No " ++ noun ++ " recorded.")

                else
                    viewPage page
        ]


{-| The nations of a faction, as the Rails nations table lists them. They share its government.
-}
viewNationsTab : Int -> NationsTabConfig msg -> Factions.Faction -> Html msg
viewNationsTab timeChars nationsTabConfig faction =
    let
        number =
            HtmlAttrs.class "text-right"

        header attrs label =
            Html.th (HtmlAttrs.attribute "scope" "col" :: attrs) [ text label ]

        -- The cells of one row, in the order they type out; rows are keyed by their place on the page.
        cells : Nation -> List ( String, String )
        cells nation =
            [ ( "name", nation.displayName )
            , ( "govCode", faction.codes.government )
            , ( "govType", faction.governmentType )
            , ( "population", format { usLocale | decimals = Exact 0, thousandSeparator = " " } (toFloat nation.population) )
            , ( "tech", Maybe.map toHexChar nation.techLevel |> Maybe.withDefault "" )
            , ( "capital", Maybe.withDefault "" nation.capital )
            , ( "gwp", Maybe.map humanGwp nation.perCapitaGwp |> Maybe.withDefault "" )
            ]

        key index cellName =
            "nation-" ++ String.fromInt index ++ "-" ++ cellName

        nationRow : Reveal -> Int -> Nation -> Html msg
        nationRow show index nation =
            let
                full cellName =
                    List.Extra.find (Tuple.first >> (==) cellName) (cells nation) |> Maybe.map Tuple.second |> Maybe.withDefault ""

                typedCell attrs cellName =
                    Html.td attrs (typed show (key index cellName) (full cellName))
            in
            Html.tr []
                [ Html.td [ HtmlAttrs.class "whitespace-nowrap" ]
                    (typed show (key index "name") nation.displayName
                        ++ typedStarportMarker (show (key index "name") == nation.displayName) nation
                    )
                , Html.td [ HtmlAttrs.class "whitespace-nowrap" ]
                    (typedCode show (key index "govCode") faction.codes.government
                        :: typed show (key index "govType") faction.governmentType
                    )
                , typedCell [ number ] "population"
                , typedCell [ number ] "tech"
                , typedCell [] "capital"
                , typedCell [ number ] "gwp"
                ]

        rows nations =
            let
                show =
                    Typewriter.reveal timeChars
                        (List.indexedMap (\index nation -> List.map (Tuple.mapFirst (key index)) (cells nation)) nations
                            |> List.concat
                        )
            in
            List.indexedMap (nationRow show) nations
    in
    viewPagedTab "nations"
        nationsTabConfig.page
        (.nations >> List.isEmpty)
        (\page ->
            column [ width fill ]
                [ Html.div [ HtmlAttrs.class "analysis-factions analysis-nations" ]
                    [ Html.table []
                        [ Html.thead []
                            [ Html.tr []
                                [ header [] "Name"
                                , header [] "Government"
                                , header [ number ] "Population"
                                , header [ number ] "TL"
                                , header [] "Capital"
                                , header [ number ] "GWP per capita"
                                ]
                            ]
                        , Html.tbody [] (rows page.nations)
                        ]
                    ]
                , viewPager page.page page.pages nationsTabConfig.onSetPage
                ]
        )


{-| A figure such as 3900 as "3.9 K", to two significant figures, as the Rails `format_gwp` helper gives it.
-}
humanGwp : Float -> String
humanGwp value =
    let
        ( scaled, unit ) =
            if value >= 1.0e12 then
                ( value / 1.0e12, " Tr" )

            else if value >= 1.0e9 then
                ( value / 1.0e9, " B" )

            else if value >= 1.0e6 then
                ( value / 1.0e6, " M" )

            else if value >= 1.0e3 then
                ( value / 1.0e3, " K" )

            else
                ( value, "" )

        twoFigures =
            if scaled <= 0 then
                scaled

            else
                let
                    step =
                        10 ^ toFloat (floor (logBase 10 scaled) - 1)
                in
                toFloat (round (scaled / step)) * step
    in
    format { usLocale | decimals = Max 1 } twoFigures ++ unit


viewPlanetoidBeltAnalysisDetail : (Sophont -> msg) -> Int -> String -> (String -> msg) -> Bool -> (StellarObject -> msg) -> PlanetoidsTabConfig msg -> CitiesTabConfig msg -> AnalyisDetailPlanetoidBeltData -> Html msg
viewPlanetoidBeltAnalysisDetail onSophont timeChars activeTab setTab isReferee onSelectObject planetoidsTabConfig citiesTabConfig data =
    let
        pd =
            data.planet

        -- Each tab lists its fields in the order they type out; see Traveller.Typewriter.
        -- Gov, law and tech build their own in their view helpers.
        show =
            Typewriter.reveal timeChars <|
                case safeTab of
                    "starport" ->
                        starportFields pd

                    "physical" ->
                        [ ( "mType", data.composition.mType )
                        , ( "sType", data.composition.sType )
                        , ( "cType", data.composition.cType )
                        , ( "oType", data.composition.oType )
                        , ( "resourceRating", data.belt.resourceRating )
                        , ( "bulk", data.belt.bulk )
                        , ( "span", data.belt.span )
                        ]

                    "atmo" ->
                        atmosphereFields pd

                    "hydro" ->
                        hydrographicsFields pd

                    "pop" ->
                        populationFields pd

                    _ ->
                        orbitalFields pd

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
                        ([ textDisplay "Starport Class" <| show "code"
                         , textDisplay "Quality" <| show "quality"
                         , if pd.starport.facilities /= "None" then
                            textDisplay "Facilities" <| show "facilities"

                           else
                            none
                         , textDisplay "Berthing" <| show "berthingCost"
                         , textDisplayAttrs "Fuel Cost"
                            (show "refinedFuelCost")
                            [ HtmlAttrs.title (starportFuelCostTooltip pd.starport.refinedFuelCost pd.starport.unrefinedFuelCost), HtmlAttrs.style "cursor" "help" ]
                         ]
                            ++ starportCapacityDisplay show pd.starport.starportCapacity
                        )

                "physical" ->
                    column [ width fill ]
                        [ viewSectionHeader "Belt Composition"
                        , column groupAttrs
                            [ textDisplay "Metallic" <| show "mType"
                            , textDisplay "Stony" <| show "sType"
                            , textDisplay "Carbonaceous" <| show "cType"
                            , textDisplay "Other" <| show "oType"
                            ]
                        , viewSectionHeader "Belt Data"
                        , column groupAttrs
                            [ textDisplay "Resource Rating" <| show "resourceRating"
                            , textDisplay "Bulk" <| show "bulk"
                            , textDisplay "Span" <| show "span"
                            ]
                        ]

                "atmo" ->
                    column groupAttrs
                        [ textDisplay "Type" <| show "type_"
                        , textDisplay "BAR" <| show "bar"
                        , textDisplay "Hazard Code" <| show "hazardCode"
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
                                    [ taintTextDisplay "Subtype" <| show "subtype"
                                    , taintTextDisplay "Severity" <| show "severity"
                                    , taintTextDisplay "Persistence" <| show "persistence"
                                    ]
                            ]
                        ]

                "hydro" ->
                    column groupAttrs
                        [ textDisplay "Percentage" <| show "percentage"
                        , if pd.hydrographics.liquid /= "" then
                            textDisplay "Liquid" <| show "liquid"

                          else
                            none
                        , textDisplay "Surface Distribution" <| show "surfaceDistribution"
                        , if pd.hydrographics.geography /= "" then
                            -- shares the distribution's reveal slot so the later slot indices stay put
                            textDisplay "Geography" <| show "geography"

                          else
                            none
                        ]

                "pop" ->
                    let
                        cultureRow1 =
                            List.take 4 pd.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (cultureKey i) /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )

                        cultureRow2 =
                            List.drop 4 pd.cultureTrait
                                |> List.indexedMap
                                    (\i ct ->
                                        if show (cultureKey (4 + i)) /= "" then
                                            viewCultureGauge ct

                                        else
                                            el [ width fill ] none
                                    )
                    in
                    column [ width fill ]
                        [ viewSectionHeader "Population"
                        , column groupAttrs
                            [ textDisplay "Population" <| show "population"
                            , textDisplay "Concentration Rating"
                                (let
                                    s =
                                        show "concentrationRating"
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
                                        show "urbanizationPercentage"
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
                                        show "urbanPopulation"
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
                                        show "majorCities"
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
                            [ textDisplay "Biomass" <| show "biomass"
                            , textDisplay "Biocomplexity" <| show "biocomplexity"
                            , textDisplay "Biodiversity" <| show "biodiversity"
                            , textDisplay "Compatibility" <| show "compatibility"
                            , textDisplay "Habitability" <| show "habitability"
                            , textDisplay "Sophonts" <| show "sophonts"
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
                    viewWorldGovernment timeChars setTab pd

                "law" ->
                    viewLawLevelDetail timeChars pd

                "tech" ->
                    viewTechLevelDetail timeChars pd

                _ ->
                    column [ width fill ]
                        [ row (spacing 40 :: groupAttrs)
                            [ narrowDisplayGrid <|
                                List.concat
                                    [ textDisplayNarrow "Orbit" <| show "orbit"
                                    , textDisplayNarrow "AU" <| show "au"
                                    , textDisplayNarrow "HZCO Dev" <| show "effectiveHZCODeviation"
                                    , textDisplayNarrow "Period (yrs)" <| show "period"
                                    , textDisplayNarrow "Retrograde" <| show "retrograde"
                                    , textDisplayNarrow "Inclination" <| show "inclination"
                                    , textDisplayNarrow "Eccentricity" <| show "eccentricity"
                                    , textDisplayNarrow "Periapsis" <| show "periapsis"
                                    , textDisplayNarrow "Apoapsis" <| show "apoapsis"
                                    ]
                            ]
                        , viewJumpShadowTable pd.jumpShadowKm
                        ]
    in
    column [ width fill ]
        [ viewTabBar safeTab setTab tabs
        , el [ HtmlAttrs.class "analysis-tab-content", width fill ] tabContent
        ]
