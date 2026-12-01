import { Controller } from "@hotwired/stimulus";

// Copies the source's text and says so on the button for a moment.
export default class extends Controller<HTMLElement> {
  static targets = ["source", "button"];
  static values = { copiedLabel: { type: String, default: "Copied" } };

  declare readonly sourceTarget: HTMLTextAreaElement;
  declare readonly buttonTarget: HTMLButtonElement;
  declare readonly copiedLabelValue: string;

  private label: string | null = null;
  private timeout: number | undefined;

  async copy(): Promise<void> {
    try {
      await navigator.clipboard.writeText(this.sourceTarget.value);
      this.showCopied();
    } catch {
      // Clipboard access can be refused; leave the text selected so the person can copy it.
      this.sourceTarget.closest("details")?.setAttribute("open", "");
      this.sourceTarget.select();
    }
  }

  disconnect(): void {
    this.reset();
  }

  private showCopied(): void {
    this.label ??= this.buttonTarget.textContent;
    this.buttonTarget.textContent = this.copiedLabelValue;
    window.clearTimeout(this.timeout);
    this.timeout = window.setTimeout(() => this.reset(), 2000);
  }

  private reset(): void {
    window.clearTimeout(this.timeout);
    if (this.label !== null) this.buttonTarget.textContent = this.label;
    this.label = null;
  }
}
