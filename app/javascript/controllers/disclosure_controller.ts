import { Controller } from "@hotwired/stimulus";

export default class extends Controller<HTMLElement> {
  static targets = ["content", "trigger"];

  declare readonly contentTarget: HTMLElement;
  declare readonly triggerTarget: HTMLButtonElement;

  toggle(): void {
    this.contentTarget.hidden = !this.contentTarget.hidden;
    this.triggerTarget.setAttribute("aria-expanded", String(!this.contentTarget.hidden));
  }
}
