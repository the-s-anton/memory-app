import { Controller } from "@hotwired/stimulus";

export default class extends Controller<HTMLElement> {
  static targets = ["content", "trigger"];

  declare readonly contentTarget: HTMLElement;
  declare readonly triggerTarget: HTMLButtonElement;

  toggle(): void {
    this.setOpen(this.contentTarget.hidden !== false);
  }

  close(): void {
    if (this.contentTarget.hidden) return;

    this.setOpen(false);
    this.triggerTarget.focus();
  }

  closeOnOutsideClick(event: Event): void {
    if (event.target instanceof Node && !this.element.contains(event.target)) this.setOpen(false);
  }

  disconnect(): void {
    this.setOpen(false);
  }

  private setOpen(open: boolean): void {
    this.contentTarget.hidden = !open;
    this.triggerTarget.setAttribute("aria-expanded", String(open));
  }
}
