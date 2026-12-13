import { Controller } from '@hotwired/stimulus';

const PERCENT = 100;
const RATIO_DECIMALS = 2;
const NO_FIGURE = '—';

// Recalculates the urban population (census × urbanisation %) as either input changes, and offers to scale the
// world's cities by the same proportion when the figure moves away from the saved one.
export default class extends Controller {
  static targets = ['census', 'percentage', 'readout', 'prompt', 'ratio', 'scaleCheckbox'];
  static values = { originalUrban: Number, cityCount: Number };

  connect() {
    this.recalculate();
  }

  recalculate() {
    const urban = this.#urbanPopulation();
    this.readoutTarget.textContent = urban === null ? NO_FIGURE : urban.toLocaleString();

    if (!this.hasPromptTarget) return;

    const offer = urban !== null && this.cityCountValue > 0 && this.originalUrbanValue > 0 &&
      urban !== this.originalUrbanValue;
    this.promptTarget.classList.toggle('hidden', !offer);

    if (offer) {
      const ratio = urban / this.originalUrbanValue;
      this.ratioTarget.textContent =
        `Urban population ${this.originalUrbanValue.toLocaleString()} → ${urban.toLocaleString()}: ` +
        `each city ×${ratio.toFixed(RATIO_DECIMALS)}.`;
    } else {
      this.#uncheckScale();
    }
  }

  #urbanPopulation() {
    const census = parseInt(this.censusTarget.value, 10);
    const percentage = parseInt(this.percentageTarget.value, 10);
    if (Number.isNaN(census) || Number.isNaN(percentage)) return null;

    return Math.round(census * percentage / PERCENT);
  }

  #uncheckScale() {
    if (!this.hasScaleCheckboxTarget) return;

    const toggleElement = this.scaleCheckboxTarget.closest('[data-controller~="boolean-toggle"]');
    const toggle = toggleElement && this.application.getControllerForElementAndIdentifier(toggleElement, 'boolean-toggle');
    if (toggle) {
      toggle.set(false);
    } else {
      this.scaleCheckboxTarget.checked = false;
    }
  }
}
