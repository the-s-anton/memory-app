import { Controller } from "@hotwired/stimulus";

// A bar drawn in block glyphs that fills to its value when it scrolls into view. The server
// renders the filled bar; with reduced motion it stays that way.
export default class extends Controller<HTMLElement> {
  static targets = ["bar"];
  static values = { percent: Number, cells: { type: Number, default: 20 } };

  declare readonly barTargets: HTMLElement[];
  declare readonly percentValue: number;
  declare readonly cellsValue: number;

  private observer: IntersectionObserver | null = null;
  private frame = 0;

  connect(): void {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    this.draw(0);
    this.observer = new IntersectionObserver(
      ([entry]) => {
        if (!entry?.isIntersecting) return;
        this.observer?.disconnect();
        this.fill();
      },
      { threshold: 0.6 },
    );
    this.observer.observe(this.element);
  }

  disconnect(): void {
    this.observer?.disconnect();
    cancelAnimationFrame(this.frame);
    this.draw(this.percentValue);
  }

  private fill(): void {
    const start = performance.now();
    const step = (now: number): void => {
      const progress = Math.min((now - start) / 1100, 1);
      const eased = 1 - (1 - progress) ** 3;
      this.draw(this.percentValue * eased);
      if (progress < 1) this.frame = requestAnimationFrame(step);
    };
    this.frame = requestAnimationFrame(step);
  }

  private draw(percent: number): void {
    const filled = Math.round((percent / 100) * this.cellsValue);
    const bar = "█".repeat(filled) + "░".repeat(this.cellsValue - filled);
    for (const target of this.barTargets) target.textContent = bar;
  }
}
