import { Controller } from "@hotwired/stimulus";
import { CRITTER_HEIGHT, CRITTER_WIDTH, type CritterPose, drawCritter } from "@/lib/critter";

// The pixel critter on its own small canvas, marching in place; still with reduced motion.
const PIXEL = 5;
const STEP_MS = 260;

export default class extends Controller<HTMLCanvasElement> {
  private frame = 0;
  private observer: IntersectionObserver | null = null;

  connect(): void {
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    const width = CRITTER_WIDTH * PIXEL;
    const height = CRITTER_HEIGHT * PIXEL + PIXEL;
    this.element.width = width * ratio;
    this.element.height = height * ratio;
    this.element.style.aspectRatio = `${width} / ${height}`;
    this.element.getContext("2d")?.setTransform(ratio, 0, 0, ratio, 0, 0);
    this.draw("stand", false);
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
    const step = Math.floor(now / STEP_MS);
    const pose: CritterPose = step % 8 === 7 ? "sniff" : step % 2 === 0 ? "walk-a" : "walk-b";
    this.draw(pose, step % 23 === 0);
    this.frame = requestAnimationFrame(this.tick);
  };

  private draw(pose: CritterPose, blinking: boolean): void {
    const context = this.element.getContext("2d");
    if (!context) return;
    const style = getComputedStyle(this.element);
    context.clearRect(0, 0, this.element.width, this.element.height);
    drawCritter(context, {
      centerX: (CRITTER_WIDTH * PIXEL) / 2,
      bottom: CRITTER_HEIGHT * PIXEL + PIXEL,
      pixel: PIXEL,
      pose,
      facing: 1,
      blinking,
      colors: {
        body: style.getPropertyValue("--critter").trim(),
        shade: style.getPropertyValue("--critter-shade").trim(),
        eye: style.getPropertyValue("--ink").trim(),
      },
    });
  }
}
