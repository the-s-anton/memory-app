import { Controller } from "@hotwired/stimulus";

// Lines of a sample page assemble from loose glyphs as it scrolls into view. The text is in the
// HTML from the start; with reduced motion it simply stays as it is.
const GLYPHS = "#*/\\=+-<>[]·:";
const LINE_DURATION = 420;
const LINE_GAP = 140;

export default class extends Controller<HTMLElement> {
  static targets = ["line"];

  declare readonly lineTargets: HTMLElement[];

  private observer: IntersectionObserver | null = null;
  private timers: number[] = [];
  private frames: number[] = [];

  connect(): void {
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    for (const line of this.lineTargets) line.classList.add("invisible");
    this.observer = new IntersectionObserver(
      ([entry]) => {
        if (!entry?.isIntersecting) return;
        this.observer?.disconnect();
        this.play();
      },
      { threshold: 0.35 },
    );
    this.observer.observe(this.element);
  }

  disconnect(): void {
    this.observer?.disconnect();
    for (const timer of this.timers) window.clearTimeout(timer);
    for (const frame of this.frames) cancelAnimationFrame(frame);
    for (const line of this.lineTargets) line.classList.remove("invisible");
  }

  private play(): void {
    this.element.setAttribute("aria-busy", "true");
    this.lineTargets.forEach((line, index) => {
      this.timers.push(window.setTimeout(() => this.assemble(line), index * LINE_GAP));
    });
    const total = this.lineTargets.length * LINE_GAP + LINE_DURATION;
    this.timers.push(window.setTimeout(() => this.element.removeAttribute("aria-busy"), total));
  }

  private assemble(line: HTMLElement): void {
    const text = line.textContent ?? "";
    const start = performance.now();
    line.classList.remove("invisible");
    const step = (now: number): void => {
      const progress = Math.min((now - start) / LINE_DURATION, 1);
      line.textContent = [...text]
        .map((character, index) => {
          if (character === " " || index / text.length < progress) return character;
          return GLYPHS[Math.floor(Math.random() * GLYPHS.length)];
        })
        .join("");
      if (progress < 1) this.frames.push(requestAnimationFrame(step));
      else line.textContent = text;
    };
    this.frames.push(requestAnimationFrame(step));
  }
}
