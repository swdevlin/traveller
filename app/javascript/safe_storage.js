// localStorage, or nothing where the browser refuses it. In an iframe on another site, just reading
// window.localStorage can throw when third-party storage is blocked; preferences are then not kept.
export const safeStorage = {
  getItem(key) {
    try {
      return window.localStorage.getItem(key)
    } catch {
      return null
    }
  },

  setItem(key, value) {
    try {
      window.localStorage.setItem(key, value)
    } catch {
      // Not kept.
    }
  },

  removeItem(key) {
    try {
      window.localStorage.removeItem(key)
    } catch {
      // Nothing was kept.
    }
  }
}
