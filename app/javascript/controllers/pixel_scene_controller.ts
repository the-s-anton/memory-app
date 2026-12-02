import { Controller } from "@hotwired/stimulus";
import { type CritterPose, drawCritter, trunkTip } from "@/lib/critter";

// The home page's hero: a landscape of text glyphs where loose notes drift down and a pixel
// critter carries each one to a growing stack of pages. Taps drop new notes. The landscape is
// drawn once into a buffer; each frame only repaints what moves. With reduced motion it draws a
// single still frame.

type Zone = 0 | 1 | 2 | 3 | 4 | 5; // empty, hatch, block, sparse, ground, under the ground
type Dust = { x: number; y: number; vx: number; vy: number; glyph: string; alpha: number };
type Note = { x: number; y: number; vy: number; word: string; state: "falling" | "resting" };
type Spark = { x: number; y: number; glyph: string; t: number; fromX: number; fromY: number };
type Colors = {
  paper: string;
  ink: string;
  muted: string;
  critter: string;
  shade: string;
};

const HATCH = ["\\", "\\", "/", "\\", "=", "\\"];
const BLOCK = ["#", "X", "■", "◆", "o", "#", "■", "x", "•"];
const SPARSE = ["/", "|", "-", "=", ".", "/", "'"];
const GROUND = ["█", "█", "▓", "#", "■", "█", "=", "▓"];
const UNDER = ["\\", "/", "|", "=", "'"];
const DUST = ["·", ".", "'", "`", ",", ":", "·", "-"];
const NOTE_WORDS = [
  "Dana → Northwind",
  "ships Friday",
  "prefers async",
  "Q3 plan",
  "#decision",
  "[[acme]]",
  "call notes",
  "renewal 12/14",
  "owner: Sam",
  "tea, no sugar",
  "pilot: 12 seats",
  "launch moved",
];
const GLYPHS_BY_ZONE: Record<Zone, string[]> = {
  0: DUST,
  1: HATCH,
  2: BLOCK,
  3: SPARSE,
  4: GROUND,
  5: UNDER,
};
const MAX_VISIBLE_PAGES = 7;

function mulberry32(seed: number): () => number {
  let state = seed;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function hash(x: number, y: number): number {
  const h = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return h - Math.floor(h);
}

// Smooth value noise in [0, 1].
function noise(x: number, y: number): number {
  const xi = Math.floor(x);
  const yi = Math.floor(y);
  const xf = x - xi;
  const yf = y - yi;
  const u = xf * xf * (3 - 2 * xf);
  const v = yf * yf * (3 - 2 * yf);
  const top = hash(xi, yi) * (1 - u) + hash(xi + 1, yi) * u;
  const bottom = hash(xi, yi + 1) * (1 - u) + hash(xi + 1, yi + 1) * u;
  return top * (1 - v) + bottom * v;
}

function pick<T>(list: readonly T[], random: () => number): T {
  return list[Math.floor(random() * list.length)] as T;
}

export default class extends Controller<HTMLElement> {
  static targets = ["canvas", "clearing", "count"];

  declare readonly canvasTarget: HTMLCanvasElement;
  declare readonly clearingTargets: HTMLElement[];
  declare readonly hasCountTarget: boolean;
  declare readonly countTarget: HTMLElement;

  private screen: CanvasRenderingContext2D | null = null;
  private buffer = document.createElement("canvas");
  private bufferContext: CanvasRenderingContext2D | null = null;
  private random = mulberry32(7);
  private colors: Colors = { paper: "", ink: "", muted: "", critter: "", shade: "" };
  private width = 0;
  private height = 0;
  private ratio = 1;
  private cellWidth = 7;
  private cellHeight = 12;
  private fontSize = 11;
  private columns = 0;
  private rows = 0;
  private zones = new Uint8Array(0);
  private groundRow = 0;
  private pixel = 4;
  private dust: Dust[] = [];
  private notes: Note[] = [];
  private sparks: Spark[] = [];
  private pages = 0;
  private critter = {
    x: 0,
    facing: 1 as 1 | -1,
    state: "wander" as "wander" | "seek" | "sniff" | "carry" | "drop",
    target: 0,
    timer: 0,
    step: 0,
    blink: 0,
  };
  private pointer: { x: number; y: number } | null = null;
  private frame = 0;
  private lastTime = 0;
  private sinceNote = 0;
  private visible = false;
  private reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)");
  private darkScheme = window.matchMedia("(prefers-color-scheme: dark)");
  private resizeObserver: ResizeObserver | null = null;
  private intersectionObserver: IntersectionObserver | null = null;

  connect(): void {
    this.screen = this.canvasTarget.getContext("2d");
    this.bufferContext = this.buffer.getContext("2d");
    if (!this.screen || !this.bufferContext) return;

    this.resizeObserver = new ResizeObserver(() => this.rebuild());
    this.resizeObserver.observe(this.element);
    this.intersectionObserver = new IntersectionObserver(([entry]) => {
      this.visible = entry?.isIntersecting ?? false;
      this.syncLoop();
    });
    this.intersectionObserver.observe(this.element);
    document.addEventListener("visibilitychange", this.syncLoop);
    this.reducedMotion.addEventListener("change", this.rebuild);
    this.darkScheme.addEventListener("change", this.rebuild);
    document.fonts.ready.then(this.rebuild);
  }

  disconnect(): void {
    this.resizeObserver?.disconnect();
    this.intersectionObserver?.disconnect();
    document.removeEventListener("visibilitychange", this.syncLoop);
    this.reducedMotion.removeEventListener("change", this.rebuild);
    this.darkScheme.removeEventListener("change", this.rebuild);
    cancelAnimationFrame(this.frame);
  }

  // Pointer and tap handlers (data-action on the hero).
  track(event: PointerEvent): void {
    const bounds = this.canvasTarget.getBoundingClientRect();
    this.pointer = { x: event.clientX - bounds.left, y: event.clientY - bounds.top };
  }

  leave(): void {
    this.pointer = null;
  }

  drop(event: PointerEvent): void {
    if (this.reducedMotion.matches) return;
    if ((event.target as Element).closest("a, button")) return;
    const bounds = this.canvasTarget.getBoundingClientRect();
    const x = event.clientX - bounds.left;
    const y = Math.min(event.clientY - bounds.top, this.groundY - this.cellHeight * 2);
    this.addNote(x, y);
  }

  private rebuild = (): void => {
    const context = this.screen;
    const bufferContext = this.bufferContext;
    if (!context || !bufferContext) return;

    const bounds = this.element.getBoundingClientRect();
    this.width = Math.round(bounds.width);
    this.height = Math.round(bounds.height);
    this.ratio = Math.min(window.devicePixelRatio || 1, 2);
    for (const canvas of [this.canvasTarget, this.buffer]) {
      canvas.width = this.width * this.ratio;
      canvas.height = this.height * this.ratio;
    }
    context.setTransform(this.ratio, 0, 0, this.ratio, 0, 0);
    bufferContext.setTransform(this.ratio, 0, 0, this.ratio, 0, 0);

    const style = getComputedStyle(this.element);
    this.colors = {
      paper: style.getPropertyValue("--paper").trim(),
      ink: style.getPropertyValue("--ink").trim(),
      muted: style.getPropertyValue("--ink-muted").trim(),
      critter: style.getPropertyValue("--critter").trim(),
      shade: style.getPropertyValue("--critter-shade").trim(),
    };
    const fontFamily = style.getPropertyValue("--font-mono").trim() || "monospace";

    this.fontSize = this.width < 640 ? 10 : this.width < 1024 ? 11 : 12;
    this.pixel = this.width < 640 ? 4 : this.width < 1024 ? 5 : 6;
    this.cellWidth = Math.round(this.fontSize * 0.62 * 10) / 10;
    this.cellHeight = Math.round(this.fontSize * 1.2);
    this.columns = Math.ceil(this.width / this.cellWidth);
    this.rows = Math.ceil(this.height / this.cellHeight);
    this.groundRow = Math.round(this.rows * (this.width < 640 ? 0.86 : 0.8));
    for (const target of [context, bufferContext]) {
      target.font = `${this.fontSize}px ${fontFamily}`;
      target.textBaseline = "top";
    }

    this.random = mulberry32(7);
    this.paintLandscape();
    this.seedScene();
    this.render();
    this.syncLoop();
  };

  private get groundY(): number {
    return this.groundRow * this.cellHeight;
  }

  // Notes start falling below the hero text, so they never cross it.
  private get noteStartY(): number {
    const textBottom = Math.max(0, ...this.clearingRects().map((rect) => rect.bottom));
    return Math.min(textBottom + this.cellHeight * 2, this.groundY - this.cellHeight * 4);
  }

  private get stackX(): number {
    return this.width * (this.width < 640 ? 0.78 : 0.64);
  }

  private paintLandscape(): void {
    const context = this.bufferContext;
    if (!context) return;
    context.fillStyle = this.colors.paper;
    context.fillRect(0, 0, this.width, this.height);

    const clearings = this.clearingRects();
    this.zones = new Uint8Array(this.columns * this.rows);
    for (let row = 0; row < this.rows; row++) {
      for (let column = 0; column < this.columns; column++) {
        const zone = this.zoneAt(column, row, clearings);
        this.zones[row * this.columns + column] = zone;
        if (zone !== 0) this.paintCell(column, row, zone);
      }
    }
  }

  private zoneAt(column: number, row: number, clearings: DOMRect[]): Zone {
    const u = column / this.columns;
    const ground = this.groundRow;
    const random = this.random();
    const x = column * this.cellWidth;
    const y = row * this.cellHeight;
    let keep = 1;
    for (const rect of clearings) {
      const dx = Math.max(rect.left - x, 0, x - rect.right);
      const dy = Math.max(rect.top - y, 0, y - rect.bottom);
      const distance = Math.hypot(dx, dy) / (this.cellHeight * 3);
      keep = Math.min(keep, Math.min(distance, 1));
    }

    // The ground: a dark band with ragged ends, edged with small peaks.
    const edgeNoise = noise(row * 0.7, 3) * 0.05;
    const groundLeft = 0.05 + edgeNoise;
    const groundRight = 0.95 - edgeNoise;
    if (row >= ground && row < ground + 4 && u > groundLeft && u < groundRight) {
      return random < 0.94 ? 4 : 0;
    }
    if (row === ground - 1 && u > groundLeft + 0.02 && u < groundRight - 0.02) {
      return random < 0.08 ? 4 : 0;
    }
    // Below the ground: a hatched reflection that narrows and fades.
    if (row >= ground + 4) {
      const depth = (row - ground - 4) / Math.max(this.rows - ground - 4, 1);
      const half = 0.3 - depth * 0.12 + noise(row * 0.3, 9) * 0.04;
      const inside = Math.abs(u - 0.5) < half;
      return inside && random < (0.42 - depth * 0.35) * keep ? 5 : 0;
    }

    // Cliffs on both sides of a bright clearing, with banded textures.
    const distance = Math.abs(u - 0.5);
    const edge = 0.15 + noise(row * 0.06, column > this.columns / 2 ? 1 : 5) * 0.1;
    if (distance < edge) {
      return random < 0.012 * keep ? 3 : 0;
    }
    const depthIn = Math.min((distance - edge) / 0.05, 1);
    const band = noise(column * 0.03 + (column > this.columns / 2 ? 40 : 0), row * 0.022);
    const zone: Zone = band < 0.45 ? 1 : band < 0.68 ? 2 : 3;
    const density = zone === 2 ? 0.92 : zone === 1 ? 0.86 : 0.42;
    const top = row / ground;
    const fade = Math.min(1, 0.55 + top * 0.8);
    return random < density * depthIn * fade * keep ? zone : 0;
  }

  private paintCell(column: number, row: number, zone: Zone, glyph?: string): void {
    const context = this.bufferContext;
    if (!context) return;
    const x = column * this.cellWidth;
    const y = row * this.cellHeight;
    context.fillStyle = this.colors.paper;
    context.fillRect(x, y, this.cellWidth, this.cellHeight);
    if (zone === 0) return;
    const character = glyph ?? this.glyphFor(zone, column, row);
    context.globalAlpha = zone === 3 || zone === 5 ? 0.7 : 1;
    context.fillStyle = this.colors.ink;
    if (character === "█") {
      context.fillRect(x, y, this.cellWidth + 0.5, this.cellHeight + 0.5);
    } else {
      context.fillText(character, x, y);
    }
    context.globalAlpha = 1;
  }

  private glyphFor(zone: Zone, column: number, row: number): string {
    if (zone === 1) return (column + row) % 4 === 0 ? "/" : pick(HATCH, this.random);
    return pick(GLYPHS_BY_ZONE[zone], this.random);
  }

  private clearingRects(): DOMRect[] {
    const origin = this.element.getBoundingClientRect();
    return this.clearingTargets.map((target) => {
      const rect = target.getBoundingClientRect();
      return new DOMRect(rect.left - origin.left, rect.top - origin.top, rect.width, rect.height);
    });
  }

  private seedScene(): void {
    const clearingLeft = this.width * 0.34;
    const clearingWidth = this.width * 0.32;
    this.dust = Array.from({ length: this.width < 640 ? 34 : 70 }, () => ({
      x: clearingLeft + this.random() * clearingWidth,
      y: this.random() * this.groundY,
      vx: (this.random() - 0.5) * 6,
      vy: -4 - this.random() * 10,
      glyph: pick(DUST, this.random),
      alpha: 0.35 + this.random() * 0.5,
    }));
    this.notes = [];
    this.sparks = [];
    this.pages = this.reducedMotion.matches ? 3 : 0;
    this.critter.x = this.width * 0.46;
    this.critter.facing = 1;
    this.critter.state = "wander";
    this.critter.target = this.width * 0.55;
    this.sinceNote = 2.5;
    if (this.reducedMotion.matches) {
      this.critter.x = this.stackX - this.pixel * 18;
      this.notes.push({
        x: this.width * 0.36,
        y: this.groundY,
        vy: 0,
        word: "ships Friday",
        state: "resting",
      });
    }
    this.updateCount();
  }

  private syncLoop = (): void => {
    cancelAnimationFrame(this.frame);
    if (this.reducedMotion.matches || !this.visible || document.hidden) return;
    this.lastTime = performance.now();
    const tick = (now: number): void => {
      const delta = Math.min((now - this.lastTime) / 1000, 0.05);
      this.lastTime = now;
      this.update(delta);
      this.render();
      this.frame = requestAnimationFrame(tick);
    };
    this.frame = requestAnimationFrame(tick);
  };

  private addNote(x: number, y: number): void {
    const word = pick(NOTE_WORDS, Math.random);
    const half = (word.length * this.cellWidth) / 2;
    this.notes.push({
      x: Math.min(Math.max(x, half + 8), this.width - half - 8),
      y,
      vy: 0,
      word,
      state: "falling",
    });
    if (this.notes.length > 4) this.notes.shift();
  }

  private update(delta: number): void {
    this.flicker();
    this.updateDust(delta);

    this.sinceNote += delta;
    if (this.sinceNote > 4.5 && this.notes.length < 2) {
      this.sinceNote = 0;
      const span = this.width < 640 ? 0.7 : 0.4;
      this.addNote(this.width * (0.5 - span / 2 + Math.random() * span), this.noteStartY);
    }
    for (const note of this.notes) {
      if (note.state !== "falling") continue;
      note.vy = Math.min(note.vy + 60 * delta, 70);
      note.y += note.vy * delta;
      if (note.y >= this.groundY) {
        note.y = this.groundY;
        note.state = "resting";
      }
    }

    this.updateCritter(delta);

    this.sparks = this.sparks.filter((spark) => {
      spark.t += delta * 1.8;
      return spark.t < 1;
    });
  }

  // The landscape shimmers: a few glyphs change each frame.
  private flicker(): void {
    const swaps = Math.ceil((this.columns * this.rows) / 900);
    for (let i = 0; i < swaps; i++) {
      const index = Math.floor(Math.random() * this.zones.length);
      const zone = this.zones[index] as Zone;
      if (zone === 0 || zone === 4) continue;
      this.paintCell(index % this.columns, Math.floor(index / this.columns), zone);
    }
  }

  private updateDust(delta: number): void {
    for (const mote of this.dust) {
      if (this.pointer) {
        const dx = mote.x - this.pointer.x;
        const dy = mote.y - this.pointer.y;
        const distance = Math.hypot(dx, dy);
        if (distance < 90 && distance > 0.1) {
          const push = (1 - distance / 90) * 160 * delta;
          mote.x += (dx / distance) * push;
          mote.y += (dy / distance) * push;
        }
      }
      mote.x += (mote.vx + Math.sin(mote.y * 0.02) * 4) * delta;
      mote.y += mote.vy * delta;
      if (mote.y < -10) {
        mote.y = this.groundY - Math.random() * 20;
        mote.x = this.width * (0.34 + Math.random() * 0.32);
      }
    }
  }

  private updateCritter(delta: number): void {
    const critter = this.critter;
    const speed = (this.width < 640 ? 34 : 48) * (critter.state === "wander" ? 0.6 : 1);
    critter.blink = critter.blink > 0 ? critter.blink - delta : Math.random() < 0.004 ? 0.15 : 0;

    const resting = this.notes.find((note) => note.state === "resting");
    if (critter.state === "wander" && resting) {
      critter.state = "seek";
    }
    if (critter.state === "seek") {
      if (!resting) {
        critter.state = "wander";
      } else {
        const side = resting.x > critter.x ? -1 : 1;
        critter.target = resting.x + side * this.pixel * 9;
      }
    }

    const distance = critter.target - critter.x;
    const moving =
      critter.state === "wander" || critter.state === "seek" || critter.state === "carry";
    if (moving && Math.abs(distance) > 2) {
      critter.facing = distance > 0 ? 1 : -1;
      critter.x += Math.sign(distance) * Math.min(Math.abs(distance), speed * delta);
      critter.step += delta * (speed / 9);
      return;
    }

    critter.timer += delta;
    if (critter.state === "wander") {
      if (critter.timer > 1.6) {
        critter.timer = 0;
        critter.target = this.width * (0.3 + Math.random() * 0.4);
      }
    } else if (critter.state === "seek" && resting) {
      critter.facing = resting.x > critter.x ? 1 : -1;
      critter.state = "sniff";
      critter.timer = 0;
      const tip = trunkTip(critter.x, this.groundY, this.pixel, critter.facing);
      const left = resting.x - (resting.word.length * this.cellWidth) / 2;
      [...resting.word].forEach((glyph, index) => {
        if (glyph === " ") return;
        this.sparks.push({
          x: tip.x,
          y: tip.y,
          glyph,
          t: -index * 0.05,
          fromX: left + index * this.cellWidth,
          fromY: resting.y - this.cellHeight,
        });
      });
      this.notes = this.notes.filter((note) => note !== resting);
    } else if (critter.state === "sniff" && critter.timer > 0.9) {
      critter.state = "carry";
      critter.timer = 0;
      critter.target = this.stackX - this.pixel * 14 * (critter.x < this.stackX ? 1 : -1);
    } else if (critter.state === "carry") {
      critter.facing = this.stackX > critter.x ? 1 : -1;
      critter.state = "drop";
      critter.timer = 0;
    } else if (critter.state === "drop" && critter.timer > 0.35) {
      this.pages += 1;
      this.updateCount();
      critter.state = "wander";
      critter.timer = 0;
    }
  }

  private updateCount(): void {
    if (!this.hasCountTarget) return;
    const label = this.pages === 1 ? "page" : "pages";
    this.countTarget.textContent = `${String(this.pages).padStart(2, "0")} ${label} filed`;
  }

  private render(): void {
    const context = this.screen;
    if (!context) return;
    context.drawImage(this.buffer, 0, 0, this.width, this.height);
    this.renderPointerHole(context);
    this.renderDust(context);
    this.renderNotes(context);
    this.renderStack(context);
    this.renderCritter(context);
    this.renderSparks(context);
  }

  // Glyphs part around the pointer, like stepping into tall grass.
  private renderPointerHole(context: CanvasRenderingContext2D): void {
    if (!this.pointer || this.reducedMotion.matches) return;
    const radius = 46;
    context.save();
    context.beginPath();
    context.arc(this.pointer.x, this.pointer.y, radius, 0, Math.PI * 2);
    context.fillStyle = this.colors.paper;
    context.globalAlpha = 0.85;
    context.fill();
    context.restore();
  }

  private renderDust(context: CanvasRenderingContext2D): void {
    context.fillStyle = this.colors.ink;
    for (const mote of this.dust) {
      const fade = Math.min(1, mote.y / (this.groundY * 0.5));
      context.globalAlpha = mote.alpha * fade;
      context.fillText(mote.glyph, mote.x, mote.y);
    }
    context.globalAlpha = 1;
  }

  private renderNotes(context: CanvasRenderingContext2D): void {
    for (const note of this.notes) {
      const width = note.word.length * this.cellWidth;
      const x = Math.round(note.x - width / 2);
      const y = Math.round(note.y - this.cellHeight - 3);
      context.fillStyle = this.colors.paper;
      context.fillRect(x - 4, y - 2, width + 8, this.cellHeight + 4);
      context.strokeStyle = this.colors.ink;
      context.lineWidth = 1;
      context.strokeRect(x - 3.5, y - 1.5, width + 7, this.cellHeight + 3);
      context.fillStyle = this.colors.ink;
      context.fillText(note.word, x, y + 1);
    }
  }

  // Filed pages: small pixel documents stacked beside the path.
  private renderStack(context: CanvasRenderingContext2D): void {
    const pixel = Math.max(2, this.pixel - 1);
    const pageWidth = 8 * pixel;
    const pageHeight = 10 * pixel;
    const visible = Math.min(this.pages, MAX_VISIBLE_PAGES);
    const baseX = Math.round(this.stackX - pageWidth / 2);
    for (let index = 0; index < visible; index++) {
      const x = baseX + (index % 2 === 0 ? 0 : pixel);
      const y = Math.round(this.groundY - pageHeight - index * pixel * 2);
      context.fillStyle = this.colors.ink;
      context.fillRect(x, y, pageWidth, pageHeight);
      context.fillStyle = this.colors.paper;
      context.fillRect(x + pixel, y + pixel, pageWidth - pixel * 2, pageHeight - pixel * 2);
      if (index === visible - 1) {
        context.fillStyle = this.colors.ink;
        context.fillRect(x + pixel * 2, y + pixel * 2, pixel * 3, pixel);
        context.fillStyle = this.colors.muted;
        for (let line = 0; line < 3; line++) {
          const lineWidth = line === 2 ? 2 : 4;
          context.fillRect(
            x + pixel * 2,
            y + pixel * (4 + line * 1.5),
            pixel * lineWidth,
            pixel / 2,
          );
        }
      }
    }
  }

  private renderCritter(context: CanvasRenderingContext2D): void {
    const critter = this.critter;
    const walking =
      critter.state === "wander" || critter.state === "seek" || critter.state === "carry";
    const moving = walking && Math.abs(critter.target - critter.x) > 2;
    let pose: CritterPose = "stand";
    if (critter.state === "sniff") pose = "sniff";
    else if (moving) pose = Math.floor(critter.step) % 2 === 0 ? "walk-a" : "walk-b";
    const bob = moving && Math.floor(critter.step) % 2 === 0 ? -1 : 0;
    drawCritter(context, {
      centerX: critter.x,
      bottom: this.groundY + bob,
      pixel: this.pixel,
      pose,
      facing: critter.facing,
      blinking: critter.blink > 0,
      colors: { body: this.colors.critter, shade: this.colors.shade, eye: this.colors.ink },
    });
  }

  private renderSparks(context: CanvasRenderingContext2D): void {
    context.fillStyle = this.colors.ink;
    for (const spark of this.sparks) {
      if (spark.t < 0) {
        context.fillText(spark.glyph, spark.fromX, spark.fromY);
        continue;
      }
      const ease = spark.t * spark.t;
      const x = spark.fromX + (spark.x - spark.fromX) * ease;
      const y = spark.fromY + (spark.y - spark.fromY) * ease - Math.sin(spark.t * Math.PI) * 14;
      context.globalAlpha = 1 - spark.t * 0.6;
      context.fillText(spark.glyph, x, y);
    }
    context.globalAlpha = 1;
  }
}
