import { applyTheme } from 'theme'
import { safeStorage } from 'safe_storage'
import { announceFocus, announceReady, becomeReferee, nameHostView, onHostSearchResults, onHostTheme, onJournalState, openHostJournal, openHostView, openLinksInNewTabs, searchByHost, showSystemToHost } from 'starmap_embed'

// Elm 0.19 refuses to set innerHTML, so server-rendered (already sanitised) Markdown is handed
// over through this element's `html` attribute instead.
class HtmlContent extends HTMLElement {
  static get observedAttributes() {
    return ['html'];
  }

  attributeChangedCallback() {
    this.innerHTML = this.getAttribute('html') || '';
  }
}

if (!customElements.get('html-content')) {
  customElements.define('html-content', HtmlContent);
}

document.addEventListener('turbo:load', async () => {
  const node = document.getElementById('root')

  if (!node || !window.Elm || !window.Elm.Main) {
    return
  }

  const serverFlags = JSON.parse(node.dataset.starmapFlags || '{}')
  const slug = serverFlags.campaignSlug || 'default'
  const embedded = serverFlags.embed === true
  // Before the app starts, so that a referee never sees the players' map first.
  if (embedded && serverFlags.hostGivesKey) {
    Object.assign(serverFlags, await becomeReferee(serverFlags.apiBaseUrl.replace(/\/api$/, '')));
  }
  const upperLeftKey = `upperLeftHex_${slug}`
  const panOffsetKey = `panOffset_${slug}`
  const hexSizeKey = `hexSize_${slug}`
  const viewModeKey = `viewMode_${slug}`
  const journeyStateKey = `journeyState_${slug}`
  const displayModeKey = `displayMode_${slug}`
  const regionDisplayKey = `regionDisplay_${slug}`
  const sectorLinesKey = `showSectorLines_${slug}`
  const subsectorLinesKey = `showSubsectorLines_${slug}`
  const backgroundNamesKey = `showBackgroundNames_${slug}`
  const jumpLogFillKey = `showJumpLogFill_${slug}`
  const jumpLogDisplayKey = `jumpLogDisplay_${slug}`
  const highlightRulesKey = `highlightRules_${slug}`
  // In a host's page a referee's plan is kept here too, and may cross systems that players do not know of.
  const routePlanKey = embedded && serverFlags.referee ? `routePlan_${slug}_referee` : `routePlan_${slug}`
  const hiddenJumpRouteIdsKey = `hiddenJumpRouteIds_${slug}`
  const upperLeft = JSON.parse(safeStorage.getItem(upperLeftKey) ?? 'null')
  const panOffset = JSON.parse(safeStorage.getItem(panOffsetKey) ?? 'null')
  const hexSize = JSON.parse(safeStorage.getItem(hexSizeKey) ?? '40')
  const viewMode = safeStorage.getItem(viewModeKey) ?? null
  const journeyState = safeStorage.getItem(journeyStateKey) ?? null
  const displayMode = safeStorage.getItem(displayModeKey) ?? null
  const regionDisplay = safeStorage.getItem(regionDisplayKey) ?? null
  const showSectorLines = JSON.parse(safeStorage.getItem(sectorLinesKey) ?? 'null')
  const showSubsectorLines = JSON.parse(safeStorage.getItem(subsectorLinesKey) ?? 'null')
  const showBackgroundNames = JSON.parse(safeStorage.getItem(backgroundNamesKey) ?? 'null')
  // Personal jump log choices override the campaign's, field by field. null = not set.
  // The old on/off toggle migrates to "none" when it was switched off.
  let jumpLogOverride = JSON.parse(safeStorage.getItem(jumpLogDisplayKey) ?? 'null')
  if (!jumpLogOverride && JSON.parse(safeStorage.getItem(jumpLogFillKey) ?? 'null') === false) {
    jumpLogOverride = { mode: 'none', fillColour: null, lineColour: null, lineStyle: null, lineWidth: null }
  }
  const highlightRules = JSON.parse(safeStorage.getItem(highlightRulesKey) ?? '[]')
  const routePlan = JSON.parse(safeStorage.getItem(routePlanKey) ?? 'null')
  const hiddenJumpRouteIds = JSON.parse(safeStorage.getItem(hiddenJumpRouteIdsKey) ?? '[]')

  const elm = window.Elm.Main.init({
    node,
    flags: {
      upperLeft,
      panOffset,
      hexSize,
      viewMode,
      journeyState,
      displayMode,
      regionDisplay,
      showSectorLines,
      showSubsectorLines,
      showBackgroundNames,
      jumpLogOverride,
      jumpLogDisplay: null,
      highlightRules,
      routePlan,
      hiddenJumpRouteIds,
      centerOn: null,
      homeLocation: null,
      embed: false,
      opensHostViews: false,
      hostSearches: false,
      hostView: null,
      ...serverFlags
    }
  })

  // Entry-link coordinates apply once. Leaving them in the URL would override
  // the saved viewport on every refresh, even after navigating elsewhere.
  if (serverFlags.centerOn) {
    const url = new URL(window.location.href)
    url.searchParams.delete('cx')
    url.searchParams.delete('cy')
    window.history.replaceState(window.history.state, '', url.toString())

    // Turbo may restore this node without fetching fresh server flags.
    delete serverFlags.centerOn
    node.dataset.starmapFlags = JSON.stringify(serverFlags)
  }

  if (elm.ports.storeInLocalStorage) {
    elm.ports.storeInLocalStorage.subscribe(value => {
      safeStorage.setItem(upperLeftKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storePanOffset) {
    elm.ports.storePanOffset.subscribe(value => {
      safeStorage.setItem(panOffsetKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeHexSize) {
    elm.ports.storeHexSize.subscribe(value => {
      safeStorage.setItem(hexSizeKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeViewMode) {
    elm.ports.storeViewMode.subscribe(value => {
      safeStorage.setItem(viewModeKey, value)
    })
  }

  if (elm.ports.storeJourneyState) {
    elm.ports.storeJourneyState.subscribe(value => {
      safeStorage.setItem(journeyStateKey, value)
    })
  }

  if (elm.ports.storeDisplayMode) {
    elm.ports.storeDisplayMode.subscribe(value => {
      safeStorage.setItem(displayModeKey, value)
    })
  }

  if (elm.ports.storeRegionDisplay) {
    elm.ports.storeRegionDisplay.subscribe(value => {
      safeStorage.setItem(regionDisplayKey, value)
    })
  }

  if (elm.ports.storeSectorLines) {
    elm.ports.storeSectorLines.subscribe(value => {
      safeStorage.setItem(sectorLinesKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeSubsectorLines) {
    elm.ports.storeSubsectorLines.subscribe(value => {
      safeStorage.setItem(subsectorLinesKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeBackgroundNames) {
    elm.ports.storeBackgroundNames.subscribe(value => {
      safeStorage.setItem(backgroundNamesKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeJumpLogDisplay) {
    elm.ports.storeJumpLogDisplay.subscribe(value => {
      safeStorage.setItem(jumpLogDisplayKey, JSON.stringify(value))
      // The legacy toggle is superseded once the new setting has been written.
      safeStorage.removeItem(jumpLogFillKey)
    })
  }

  if (elm.ports.storeHighlightRules) {
    elm.ports.storeHighlightRules.subscribe(value => {
      safeStorage.setItem(highlightRulesKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeRoutePlan) {
    elm.ports.storeRoutePlan.subscribe(value => {
      safeStorage.setItem(routePlanKey, JSON.stringify(value))
    })
  }

  if (elm.ports.storeHiddenJumpRouteIds) {
    elm.ports.storeHiddenJumpRouteIds.subscribe(value => {
      safeStorage.setItem(hiddenJumpRouteIdsKey, JSON.stringify(value))
    })
  }

  if (elm.ports.navigateToUrl) {
    elm.ports.navigateToUrl.subscribe(url => {
      window.open(url, '_blank');
    })
  }

  if (elm.ports.navigateToUrlSameTab) {
    elm.ports.navigateToUrlSameTab.subscribe(url => {
      if (embedded) {
        window.open(url, '_blank')
      } else {
        window.location.href = url;
      }
    })
  }

  if (elm.ports.openHostView) elm.ports.openHostView.subscribe(openHostView)
  if (elm.ports.showSystemToHost) elm.ports.showSystemToHost.subscribe(showSystemToHost)
  if (elm.ports.openHostJournal) elm.ports.openHostJournal.subscribe(openHostJournal)
  if (elm.ports.searchByHost) elm.ports.searchByHost.subscribe(searchByHost)
  if (elm.ports.nameHostView) elm.ports.nameHostView.subscribe(nameHostView)

  if (elm.ports.setTheme) {
    elm.ports.setTheme.subscribe(theme => {
      applyTheme(theme)
    })
  }

  if (elm.ports.toggleDialog) {
    elm.ports.toggleDialog.subscribe(id => {
      const dialog = document.querySelector(`#${id}`)

      if (!dialog) {
        console.error(`Dialog with id ${id} not found`)
        return
      }

      if (dialog.open) {
        dialog.close()
      } else {
        dialog.showModal()
      }
    })
  }

  document.addEventListener('keydown', (e) => {
    if (e.key !== '/') return;
    const tag = document.activeElement.tagName.toUpperCase();
    if (['INPUT', 'TEXTAREA', 'SELECT'].includes(tag)) return;
    e.preventDefault();
    const wrapper = document.getElementById('starmap-search');
    const input = (wrapper && wrapper.querySelector('input')) || node.querySelector('input[type="text"]');
    if (input) input.focus();
  });

  if (embedded) {
    openLinksInNewTabs()
    announceFocus()
    if (elm.ports.hostTheme) onHostTheme(serverFlags.themeOptions.map(({ key }) => key), elm.ports.hostTheme.send)
    if (elm.ports.hostSearchResults) onHostSearchResults(elm.ports.hostSearchResults.send)
    if (elm.ports.hostJournalState) onJournalState(elm.ports.hostJournalState.send)
    announceReady(slug, serverFlags)
  }
})
