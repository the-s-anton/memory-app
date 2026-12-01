import { type ActionEvent, Controller } from "@hotwired/stimulus";
import { rememberPreference } from "../lib/preference_cookie";

// The header's theme menu: light, dark or system. The choice lands on <html data-theme> at once
// and in a cookie, so the server renders the same theme on the next page (LayoutHelper#theme).

export default class extends Controller<HTMLElement> {
  static targets = ["option"];
  static values = { cookie: String };

  declare readonly optionTargets: HTMLButtonElement[];
  declare readonly cookieValue: string;

  choose(event: ActionEvent): void {
    const theme = String(event.params.name);

    document.documentElement.dataset.theme = theme;
    rememberPreference(this.cookieValue, theme);
    for (const option of this.optionTargets) {
      option.setAttribute("aria-checked", String(option.dataset.themeNameParam === theme));
    }
  }
}
