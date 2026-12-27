# The starmap in Foundry VTT

The My Traveller Universe module for Foundry VTT shows a campaign's starmap in an iframe, at:

```text
/c/:campaign_slug/starmap/embed
```

It is the ordinary starmap (`StarmapEmbedsController` inherits from `StarmapsController`), but any site may frame it, it changes
nothing, and it shows what players may see unless the host gives it the referee's API key.

## Who may show it

Any site, so a referee has nothing to register: they enter the campaign's slug in the Foundry module. Only this page may be
framed. Every other page, the normal starmap included, keeps `X-Frame-Options: SAMEORIGIN`.

This is safe because the page ignores who is signed in, as below. Do not add anything to it that depends on the session, or
that makes a change, without restricting who may frame it.

## Who sees what

The embed answers as it would an anonymous visitor, even if the browser is signed in to MTU as the referee. Only the campaign's
API token makes it the referee's:

- the page's Elm flags point it at `/c/:campaign_slug/starmap/embed/api` and `.../embed/starmap/data` for all its data;
- those routes have the default `embedded: true`, which makes the code that reads the session cookie find nobody
  (`EmbeddedRequest`). Request parameters cannot change it. The API token is accepted, as in the rest of the API;
- only reads have a route there, so nothing can be modified, even with the token.

A signed-in referee's browser sends its cookie to any site's frame, so the cookie proves nothing. A site can only have the token if
the referee gave it.

A new read that the starmap makes needs a route under `starmap/embed` too. A test in
`test/controllers/starmap_embeds_controller_test.rb` fails until it is added or listed as left out. Reads that check for the referee
must use `Current.referee_access?`, which includes the token. `Current.owns_campaign?` is only the session, so it is never true here.

Without the token, the embed shows a player what the public starmap does, no more and no less. Some of what a low survey index hides
is hidden by the Elm application, not by the server, in both.

## The referee's view

A host that has the referee's API key adds `?referee=host`. Before the map starts:

1. the page posts `{ type: 'starmap.needApiKey', version: 1 }`;
2. the host answers `{ type: 'starmap.apiKey', version: 1, apiKey }`, addressed to MTU's origin, or with `apiKey: null` to decline;
3. the page checks the key at `/c/:campaign_slug/starmap/embed/referee`, which also gives it the tags, then adds it to every read.

Without an answer in 5 seconds, or with a key that is refused, the map starts as a player's. `referee` in `starmap.ready` says which
it is. If the host gave a key that did not work, `refereeProblem` is `refused` (it is not the campaign's API token) or `unchecked`
(MTU could not be asked, or failed), and otherwise it is `null`.

The key is only ever in a message and in the `Authorization` header. Never put it in an address, storage or the page's HTML. The host
must only give it for the referee.

In Elm, `isReferee` is true but `canEdit` is not, so what edits MTU is hidden: use `canEdit` for any new control that does. The
survey overlays are the campaign's. Turning one on or off lasts until the page is loaded again. A planned route is kept in the
browser, apart from the players' one.

## When the frame stays blank

| Browser console or network tab | Cause |
| --- | --- |
| `X-Frame-Options` or `frame-ancestors` is mentioned | A proxy in front of Rails is adding the header. Rails does not send it for this page. |
| 404 for `starmap/embed` | No campaign has that slug. |

Check the headers through the public address, since a proxy can change them:

```bash
curl -sD - -o /dev/null https://mytravelleruniverse.net/c/charted/starmap/embed | grep -i 'frame'
```

Expect no output. For the normal starmap (without `/embed`), expect `x-frame-options: SAMEORIGIN`.

## What differs in the frame

- Preferences are kept in the browser's storage for the frame, which is usually separate from an MTU tab's. If the browser blocks
  it, the map works but forgets them.
- Links open in a new tab.
- The host sets the theme, so the map has no theme menu. See below.
- When it has started, the page posts `{ type: 'starmap.ready', version: 1, campaignSlug, referee, refereeProblem }` to its host.

## Theme

The host has the setting. It adds the theme's key to the address of every page it shows, such as `?theme=zhodani`. The keys are in
`ApplicationHelper::THEMES`, and any other value, or none, gives `dark`. MTU's theme cookie is not read or changed.

When the setting changes, the host posts `{ type: 'starmap.theme', version: 1, theme }` to each page, which changes colour without
loading again. The page ignores a key it does not know.

The Foundry module has its own copy of the list, in `scripts/starmap-theme.js`, so add a new theme there too.

## Stars and objects in windows of their own

A host that adds `?windows=1` to the address says it can open windows. Clicking a star, planet, belt, gas giant or moon, or **Travel Times**, then
posts `{ type: 'starmap.openView', version: 1, view, ref, x, y }` to it instead of opening a modal. `view` is `star` (`ref` is
the star's orbit sequence, such as `A`), `object` (`ref` is its id) or `travel` (`ref` is `system`), and `x` and `y` are the hex of its star system.

The host shows the same page with those as parameters (`?windows=1&view=star&ref=A&x=3&y=-7`). It loads that star system only
and fills the frame with what was asked for (`Traveller.HostView`), by the code that draws the modal, so it hides the same
things from players. It posts `{ type: 'starmap.viewTitle', version: 1, title }` when it has loaded.

Every embedded page posts `{ type: 'starmap.focus', version: 1 }` when it gets the focus, for the host to bring its window
forward. The normal starmap and hosts without `windows=1` keep the modals.

## The reference search

A host can show the search of the rulebooks on its own, at `?windows=1&view=reference`. It needs nothing else in the address.

Without the API key the page's own search is a player's: it finds only the rulebooks that players may search. A host that has
the referee's key, and does not give it to the page, adds `?search=host`, on this page and on the starmap, whose side panel has the same search. The page then
posts `{ type: 'starmap.search', version: 1, query }`. The host searches at `/c/:campaign_slug/api/rulebooks/search` with the key, and
answers `{ type: 'starmap.searchResults', version: 1, groups }`, where `groups` is the JSON it got, or `null` if that failed.

The host must only do this for the referee.

## The journal of a star system

With `?windows=1`, the page posts `{ type: 'starmap.systemShown', version: 1, systemId }` when its side panel shows a star system.
The host answers with `{ type: 'starmap.journalState', version: 1, systemId, state }`, and again when that changes. `state` says
which button the side panel has: `journal` (**Journal**), `import` (**Import**) or anything else for none. A host that does not
answer gets no button.

The button posts `{ type: 'starmap.openJournal', version: 1, systemId }`. The host decides what the user may do, and gets the data
from the API itself: these messages hold nothing but the id.

## Counting its use

The admin metrics page shows how Foundry is used (`FeatureUsage::Foundry` and the `FeatureUsage::Foundry*Metric` classes). The
`FoundryClient` concern recognises its requests:

- anything under `/starmap/embed` is taken to be Foundry, the only host there is. A second host would need a path of its own;
- the module's own requests carry `X-MTU-Client: foundry/<version>`. Those that fetch a journal also carry `X-MTU-Action`, which is
  `import` or `refresh`. The star systems of a subsector import carry no action, so it counts once.

Neither is proof of anything, so never decide access by them.
