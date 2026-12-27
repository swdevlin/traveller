// What the starmap does differently in another site's iframe, such as Foundry VTT (StarmapEmbedsController).

// Other pages cannot be framed, so a link followed in place (one in a system's notes, for example) would leave a blank
// window. Runs in the capture phase, before Turbo and Elm handle the click.
export function openLinksInNewTabs() {
  // The app's relative links are written for the normal starmap's address, which is this one without /embed.
  const starmapUrl = new URL(window.location.pathname.replace(/\/embed\/?$/, ''), window.location.origin)

  document.addEventListener('click', (event) => {
    const link = event.target.closest?.('a[href]')
    if (!link || link.getAttribute('href').startsWith('#')) return

    link.href = new URL(link.getAttribute('href'), starmapUrl).href
    link.target = '_blank'
    link.rel = 'noopener'
  }, true)
}

// The messages hold only what anyone may see, or what was typed in a search, so they may go to any origin. A host that gave
// the page the referee's API key may also be sent what only the referee sees, such as the name of a system.
function tellHost(type, details = {}) {
  if (window.parent === window) return

  window.parent.postMessage({ type, version: 1, ...details }, '*')
}

// Tells the host the map started: it cannot see into the frame, and a blocked or failed page still fires `load`.
// `referee` says whether it shows what the referee may see. If the host has the API key and it does not, `refereeProblem` says
// why: 'refused' if the key is wrong, or 'unchecked' if MTU could not be asked.
export function announceReady(campaignSlug, { referee = false, refereeProblem = null } = {}) {
  tellHost('starmap.ready', { campaignSlug, referee, refereeProblem })
}

// Together less than the time that the Foundry module waits for the page before it says that something is wrong.
const API_KEY_TIMEOUT_MS = 5000;
const REFEREE_CHECK_TIMEOUT_MS = 10000;

// The key comes in a message, not in the page's address, which would put it in logs and the browser's history.
// Gives null if the host declines or does not answer.
function askHostForApiKey() {
  if (window.parent === window) return Promise.resolve(null);

  return new Promise((resolve) => {
    const finish = (apiKey) => {
      clearTimeout(timer);
      window.removeEventListener('message', onMessage);
      resolve(apiKey);
    };
    const onMessage = ({ source, data }) => {
      if (source !== window.parent || data?.type !== 'starmap.apiKey' || data.version !== 1) return;

      finish(typeof data.apiKey === 'string' ? data.apiKey : null);
    };
    const timer = setTimeout(() => finish(null), API_KEY_TIMEOUT_MS);
    window.addEventListener('message', onMessage);
    tellHost('starmap.needApiKey');
  });
}

// Elm sends its requests with XMLHttpRequest. Adding the key here covers all of them, and keeps it out of the app. It is only
// added to what the embedded page reads from MTU, never to a request to another address.
function authoriseRequests(embedPath, apiKey) {
  const { open } = XMLHttpRequest.prototype;
  XMLHttpRequest.prototype.open = function (method, url, ...rest) {
    open.call(this, method, url, ...rest);
    const { origin, pathname } = new URL(url, window.location.href);
    if (origin === window.location.origin && pathname.startsWith(`${embedPath}/`)) {
      this.setRequestHeader('Authorization', `Bearer ${apiKey}`);
    }
  };
}

// Gets the referee's API key from the host and checks it. Gives what the page needs to be the referee's, or why it stays a
// player's (see announceReady). The key is kept in memory only: never store it, show it or put it in an address.
export async function becomeReferee(embedPath) {
  const apiKey = await askHostForApiKey();
  if (!apiKey) return { referee: false };

  try {
    const response = await fetch(`${embedPath}/referee`, {
      headers: { Accept: 'application/json', Authorization: `Bearer ${apiKey}` },
      signal: AbortSignal.timeout(REFEREE_CHECK_TIMEOUT_MS)
    });
    if (response.status === 401) return { referee: false, refereeProblem: 'refused' };
    if (!response.ok) return { referee: false, refereeProblem: 'unchecked' };

    const { tag_options: tagOptions } = await response.json();
    authoriseRequests(embedPath, apiKey);
    return { referee: true, tagOptions };
  } catch {
    return { referee: false, refereeProblem: 'unchecked' };
  }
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
