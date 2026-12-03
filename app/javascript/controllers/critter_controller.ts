import { Controller } from "@hotwired/stimulus";
import { CRITTER_HEIGHT, CRITTER_WIDTH, type CritterPose, drawCritter } from "@/lib/critter";

// The pixel critter on its own small canvas, hopping in place; still with reduced motion.
const PIXEL = 5;
const LIFT = 4;
const HOP_MS = 900;

export default class extends Controller<HTMLCanvasElement> {
  private frame = 0;
  private observer: IntersectionObserver | null = null;

  connect(): void {
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    const width = CRITTER_WIDTH * PIXEL;
    const height = (CRITTER_HEIGHT + LIFT) * PIXEL;
    this.element.width = width * ratio;
    this.element.height = height * ratio;
    this.element.style.aspectRatio = `${width} / ${height}`;
    this.element.getContext("2d")?.setTransform(ratio, 0, 0, ratio, 0, 0);
    this.draw("stand", 0);
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return;

    this.observer = new IntersectionObserver(([entry]) => {
      cancelAnimationFrame(this.frame);
      if (entry?.isIntersecting) this.frame = requestAnimationFrame(this.tick);
    });
    this.observer.observe(this.element);
  }

  disconnect(): void {
    this.observer?.disconnect();
    cancelAnimationFrame(this.frame);
  }

  private tick = (now: number): void => {
    // A hop takes the first half of each beat; it rests for the second.
    const t = (now % HOP_MS) / HOP_MS;
    const hop = Math.min(t / 0.5, 1);
    const airborne = hop > 0.12 && hop < 0.9;
    const pose: CritterPose =
      t >= 0.5 ? (t < 0.58 ? "squash" : "stand") : airborne ? "air" : "squash";
    this.draw(pose, t < 0.5 ? Math.sin(hop * Math.PI) * LIFT * PIXEL : 0);
    this.frame = requestAnimationFrame(this.tick);
  };

  private draw(pose: CritterPose, lift: number): void {
    const context = this.element.getContext("2d");
    if (!context) return;
    const style = getComputedStyle(this.element);
    context.clearRect(0, 0, this.element.width, this.element.height);
    drawCritter(context, {
      centerX: (CRITTER_WIDTH * PIXEL) / 2,
      bottom: (CRITTER_HEIGHT + LIFT) * PIXEL - Math.round(lift),
      pixel: PIXEL,
      pose,
      facing: 1,
      blinking: false,
      colors: {
        body: style.getPropertyValue("--critter").trim(),
        shade: style.getPropertyValue("--critter-shade").trim(),
        bolt: style.getPropertyValue("--spark").trim(),
        ink: style.getPropertyValue("--ink").trim(),
        paper: style.getPropertyValue("--paper").trim(),
      },
    });
  }
}
