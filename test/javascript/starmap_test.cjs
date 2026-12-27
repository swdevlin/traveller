const { test } = require('node:test')
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')
const vm = require('node:vm')

const source = readFileSync('app/javascript/starmap.js', 'utf8')
  .replace(/^import .*$/gm, '')
  .replaceAll('safeStorage', 'localStorage')

function loadMap(href, flags, saved = new Map()) {
  const listeners = {}
  const ports = {}
  let initFlags
  const node = { dataset: { starmapFlags: JSON.stringify(flags) } }
  const window = {
    location: { href },
    history: {
      state: { navigation: 'preserved' },
      replaceState(state, title, url) {
        this.state = state
        window.location.href = url
      }
    },
    Elm: { Main: { init({ flags }) {
      initFlags = flags
      return { ports: Object.fromEntries(
        ['storeInLocalStorage', 'storePanOffset', 'storeHexSize'].map(name =>
          [name, { subscribe(callback) { ports[name] = callback } }])
      ) }
    } } }
  }
  vm.runInNewContext(source, {
    window, URL, HTMLElement: class {},
    customElements: { get() { return true } },
    document: {
      getElementById() { return node },
      addEventListener(name, callback) { listeners[name] = callback }
    },
    localStorage: {
      getItem(key) { return saved.get(key) ?? null },
      setItem(key, value) { saved.set(key, value) }
    }
  })
  listeners['turbo:load']()
  return { window, node, ports, flags: initFlags }
}

test('entry coordinates apply once; refresh restores the newly saved viewport', () => {
  const saved = new Map()
  const first = loadMap('https://example.test/c/demo/starmap?cx=10&cy=20&other=keep#map',
    { campaignSlug: 'demo', centerOn: [10, 20] }, saved)
  assert.equal(JSON.stringify(first.flags.centerOn), '[10,20]')
  assert.equal(first.window.location.href, 'https://example.test/c/demo/starmap?other=keep#map')
  assert.deepEqual(first.window.history.state, { navigation: 'preserved' })

  first.ports.storeInLocalStorage([100, 200])
  first.ports.storePanOffset([0, 0])
  first.ports.storeHexSize(60)
  const refreshed = loadMap(first.window.location.href,
    JSON.parse(first.node.dataset.starmapFlags), saved)
  assert.equal(refreshed.flags.centerOn, null)
  assert.equal(JSON.stringify(refreshed.flags.upperLeft), '[100,200]')
  assert.equal(JSON.stringify(refreshed.flags.panOffset), '[0,0]')
  assert.equal(refreshed.flags.hexSize, 60)
})

test('ordinary map loads preserve the URL', () => {
  const href = 'https://example.test/c/demo/starmap?other=keep#map'
  const result = loadMap(href, { campaignSlug: 'demo' })
  assert.equal(result.window.location.href, href)
  assert.equal(result.flags.centerOn, null)
})

// The embed's own functions, with a host that answers the request for the API key.
async function becomeRefereeWith({ apiKey, status = 200, from = 'host' }) {
  const embedSource = readFileSync('app/javascript/starmap_embed.js', 'utf8').replace(/^export /gm, '')
  const listeners = new Set()
  const messages = []
  const fetched = []
  const host = { postMessage(data) {
    messages.push(data)
    const reply = { type: 'starmap.apiKey', version: 1, apiKey }
    for (const listener of [...listeners]) listener({ source: from === 'host' ? host : {}, data: reply })
  } }
  class XMLHttpRequest {
    headers = {}
    open(method, url) { this.url = url }
    setRequestHeader(name, value) { this.headers[name] = value }
  }
  const window = {
    parent: host,
    location: { href: 'https://mtu.test/c/demo/starmap/embed?referee=host', origin: 'https://mtu.test' },
    addEventListener(name, listener) { listeners.add(listener) },
    removeEventListener(name, listener) { listeners.delete(listener) }
  }
  const context = vm.createContext({
    window, XMLHttpRequest, URL, AbortSignal, clearTimeout,
    setTimeout: (callback) => setTimeout(callback, 5),
    async fetch(url, options) {
      fetched.push({ url, options })
      if (status === 0) throw new TypeError('no connection')
      return { ok: status === 200, status, json: async () => ({ tag_options: [{ code: 'a', name: 'a' }] }) }
    }
  })
  vm.runInContext(embedSource, context)
  const access = await vm.runInContext("becomeReferee('/c/demo/starmap/embed')", context)
  const authorisation = (url) => {
    const request = new XMLHttpRequest()
    request.open('GET', url)
    return request.headers.Authorization
  }
  return { access, authorisation, messages, fetched }
}

test('a good API key makes the embed the referee\'s, and goes only to the embed\'s own reads', async () => {
  const { access, authorisation, messages, fetched } = await becomeRefereeWith({ apiKey: 'key' })

  assert.equal(JSON.stringify(access), '{"referee":true,"tagOptions":[{"code":"a","name":"a"}]}')
  assert.equal(fetched[0].url, '/c/demo/starmap/embed/referee')
  assert.equal(authorisation('/c/demo/starmap/embed/api/star_map?ulx=1'), 'Bearer key')
  for (const url of ['https://evil.test/c/demo/starmap/embed/api', '/c/demo/api/star_map', '/c/demo/starmap/embedded', '/c/demo/starmap/embed/../../api']) {
    assert.equal(authorisation(url), undefined, url)
  }
  assert.doesNotMatch(JSON.stringify(messages), /"key"/)
})

test('the embed stays a player\'s without a good API key from its host', async () => {
  for (const [options, refereeProblem] of [
    [{ apiKey: null }], [{ apiKey: '' }], [{ apiKey: 'key', from: 'elsewhere' }],
    [{ apiKey: 'key', status: 401 }, 'refused'],
    [{ apiKey: 'key', status: 500 }, 'unchecked'], [{ apiKey: 'key', status: 0 }, 'unchecked']
  ]) {
    const { access, authorisation } = await becomeRefereeWith(options)

    assert.equal(access.referee, false, JSON.stringify(options))
    assert.equal(access.refereeProblem, refereeProblem, JSON.stringify(options))
    assert.equal(authorisation('/c/demo/starmap/embed/api/star_map'), undefined)
  }
})
