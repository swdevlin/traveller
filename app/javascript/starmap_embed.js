// What the starmap does differently in another site's iframe, such as Foundry VTT (StarmapEmbedsController).

// Other pages cannot be framed, so a link followed in place (one in a system's notes, for example) would leave a blank
// window. Runs in the capture phase, before Turbo and Elm handle the click.
export function openLinksInNewTabs() {
  document.addEventListener('click', (event) => {
    const link = event.target.closest?.('a[href]')
    if (!link || link.getAttribute('href').startsWith('#')) return

    link.target = '_blank'
    link.rel = 'noopener'
  }, true)
}

// The messages hold only what anyone may see, or what was typed in a search, so they may go to any origin.
function tellHost(type, details = {}) {
  if (window.parent === window) return

  window.parent.postMessage({ type, version: 1, ...details }, '*')
}

// Tells the host the map started: it cannot see into the frame, and a blocked or failed page still fires `load`.
export function announceReady(campaignSlug) {
  tellHost('starmap.ready', { campaignSlug })
}

// The host cannot see clicks in the frame either, and needs them to bring its window forward.
export function announceFocus() {
  window.addEventListener('focus', () => tellHost('starmap.focus'))
}

// Asks the host for a window with one star or object. Only used if the host said it has them (?windows=1).
export function openHostView({ view, ref, x, y }) {
  tellHost('starmap.openView', { view, ref, x, y })
}

// Tells the host which star system the side panel shows, so that it can say whether there is a journal for it.
export function showSystemToHost(systemId) {
  tellHost('starmap.systemShown', { systemId })
}

// The host has the setting for the theme. It is in the page's address when it loads, and in a message when it changes.
// `themes` are the keys of those there are. Not kept: the cookie is for MTU's own pages.
export function onHostTheme(themes, callback) {
  window.addEventListener('message', ({ source, data }) => {
    if (source !== window.parent || data?.type !== 'starmap.theme' || data.version !== 1) return
    if (!themes.includes(data.theme)) return

    document.documentElement.dataset.theme = data.theme
    callback(data.theme)
  })
}

// Calls back with what the host says: { systemId, state }. Any site may be the host, so this only chooses a button.
export function onJournalState(callback) {
  window.addEventListener('message', ({ source, data }) => {
    if (source !== window.parent || data?.type !== 'starmap.journalState' || data.version !== 1) return
    if (!Number.isSafeInteger(data.systemId) || typeof data.state !== 'string') return

    callback({ systemId: data.systemId, state: data.state })
  })
}

// Asks the host to search the rulebooks. Only used if the host said it does (?search=host).
export function searchByHost(query) {
  tellHost('starmap.search', { query })
}

// Calls back with what the search endpoint gave the host, or null if that failed.
export function onHostSearchResults(callback) {
  window.addEventListener('message', ({ source, data }) => {
    if (source !== window.parent || data?.type !== 'starmap.searchResults' || data.version !== 1) return

    callback(data.groups ?? null)
  })
}

// Asks the host to open the journal of a star system, or to import it.
export function openHostJournal(systemId) {
  tellHost('starmap.openJournal', { systemId })
}

// Tells the host what that window shows.
export function nameHostView(title) {
  tellHost('starmap.viewTitle', { title })
}
