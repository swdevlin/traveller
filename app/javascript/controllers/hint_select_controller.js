import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  static targets = ['input', 'label', 'meta', 'panel', 'search', 'option', 'group']

  connect () {
    this._handleOutsideClick = this._handleOutsideClick.bind(this)
    document.addEventListener('click', this._handleOutsideClick)
  }

  disconnect () {
    document.removeEventListener('click', this._handleOutsideClick)
  }

  toggle () {
    this.panelTarget.classList.toggle('hidden')
    if (this.hasSearchTarget && !this.panelTarget.classList.contains('hidden')) {
      this.searchTarget.value = '';
      this.filter();
      this.searchTarget.focus();
    }
  }

  // Only for a list with a search field: hides the options that do not match, and any group left with none.
  filter () {
    const query = this.searchTarget.value.trim().toLowerCase();
    this.optionTargets.forEach((option) => {
      option.hidden = !option.textContent.toLowerCase().includes(query);
    });
    this.groupTargets.forEach((group) => {
      group.hidden = !group.querySelector('[data-hint-select-target~="option"]:not([hidden])');
    });
  }

  selectFirst () {
    const match = this.optionTargets.find((option) => !option.hidden);
    if (match && this.searchTarget.value.trim() !== '') match.click();
  }

  select (event) {
    const btn = event.currentTarget
    this.inputTarget.value = btn.dataset.value
    this.labelTarget.textContent = btn.dataset.label
    if (this.hasMetaTarget) {
      this.metaTarget.textContent = btn.dataset.meta || ''
    }
    this.panelTarget.classList.add('hidden')
    this.inputTarget.dispatchEvent(new Event('change', { bubbles: true }))
  }

  _handleOutsideClick (event) {
    if (!this.element.contains(event.target)) {
      this.panelTarget.classList.add('hidden')
    }
  }
}
