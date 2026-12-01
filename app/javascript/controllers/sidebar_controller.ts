import { Controller } from "@hotwired/stimulus";
import { rememberPreference } from "../lib/preference_cookie";

// The design system's sidebar (layouts/_sidebar): on desktop it collapses to icons and the state
// is kept in a cookie, so the server renders it and live refreshes keep it. On phones it opens
// as a sheet over the page.
const DESKTOP = "(min-width: 48rem)";

export default class extends Controller<HTMLElement> {
  static targets = ["trigger"];
  static values = { cookie: String };

  declare readonly triggerTarget: HTMLButtonElement;
  declare readonly cookieValue: string;

  toggle(event: Event): void {
    event.preventDefault();

    if (matchMedia(DESKTOP).matches) {
      const state = this.element.dataset.sidebarState === "collapsed" ? "expanded" : "collapsed";
      this.element.dataset.sidebarState = state;
      rememberPreference(this.cookieValue, state);
      this.triggerTarget.setAttribute("aria-expanded", String(state === "expanded"));
    } else {
      this.setMobileOpen(this.element.dataset.sidebarMobile !== "open");
    }
  }

  closeMobile(): void {
    if (this.element.dataset.sidebarMobile !== "open") return;

    this.setMobileOpen(false);
    this.triggerTarget.focus();
  }

  private setMobileOpen(open: boolean): void {
    this.element.dataset.sidebarMobile = open ? "open" : "closed";
    this.triggerTarget.setAttribute("aria-expanded", String(open));
  }
}
