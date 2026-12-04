import { Controller } from "@hotwired/stimulus";
import { boltTip, type CritterPose, drawCritter } from "@/lib/critter";

// The home page's hero: a night library drawn in text glyphs (shelves of books around a tall
// arched window onto the moon and twinkling stars) where loose notes drift down and a pixel
// critter hops over to zap each one into a growing stack of pages. Taps drop new notes. The scene
// is drawn once into a buffer; each frame repaints only what moves. With reduced motion it draws
// one still frame.

const Zone = {
  empty: 0,
  ground: 1,
  moon: 2,
  dust: 3,
  book: 4,
  shelf: 5,
  frame: 6,
  floor: 7,
  lamp: 8,
} as const;
type Zone = (typeof Zone)[keyof typeof Zone];

type Mote = { x: number; y: number; vx: number; vy: number; glyph: string; alpha: number };
type Note = { x: number; y: number; vy: number; word: string; state: "falling" | "resting" };
type Star = { x: number; y: number; phase: number; speed: number; warm: boolean };
type Spark = { x: number; y: number; glyph: string; t: number; fromX: number; fromY: number };
type Colors = {
  paper: string;
  ink: string;
  muted: string;
  critter: string;
  shade: string;
  spark: string;
};

const GLYPHS: Record<Zone, readonly string[]> = {
  [Zone.empty]: ["·", "."],
  [Zone.ground]: ["▓", "#", "■", "=", "▒", "#", "▓"],
  [Zone.moon]: ["█"],
  [Zone.dust]: [".", "·", ":", "'", "`"],
  [Zone.book]: ["║", "▌", "▐", "█", "▓", "▒", "│", "‖"],
  [Zone.shelf]: ["═", "═", "═", "▀"],
  [Zone.frame]: ["│"],
  [Zone.floor]: ["/", "\\", "|"],
  [Zone.lamp]: ["◆"],
};
const STAR_GLYPHS = ["·", "+", "*", "✦"] as const;
const ALPHA: Partial<Record<Zone, number>> = {
  [Zone.dust]: 0.45,
  [Zone.floor]: 0.4,
  [Zone.frame]: 0.85,
};
const MOTES = ["·", ".", "'", "`", "·", "*"];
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
const MAX_VISIBLE_PAGES = 7;
const HOP_SECONDS = 0.38;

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
  private colors: Colors = { paper: "", ink: "", muted: "", critter: "", shade: "", spark: "" };
  private width = 0;
  private height = 0;
  private cellWidth = 7;
  private cellHeight = 12;
  private columns = 0;
  private rows = 0;
  private zones = new Uint8Array(0);
  private groundRow = 0;
  private pixel = 4;
  private clearings: DOMRect[] = [];
  private motes: Mote[] = [];
  private notes: Note[] = [];
  private sparks: Spark[] = [];
  private stars: Star[] = [];
  private clock = 0;
  private pages = 0;
  private critter = {
    x: 0,
    facing: 1 as 1 | -1,
    state: "wander" as "wander" | "seek" | "zap" | "carry" | "drop",
    target: 0,
    timer: 0,
    blink: 0,
    hop: null as { from: number; to: number; t: number } | null,
    landed: 0,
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
    const screen = this.screen;
    const bufferContext = this.bufferContext;
    if (!screen || !bufferContext) return;

    const bounds = this.element.getBoundingClientRect();
    this.width = Math.round(bounds.width);
    this.height = Math.round(bounds.height);
    const ratio = Math.min(window.devicePixelRatio || 1, 2);
    for (const canvas of [this.canvasTarget, this.buffer]) {
      canvas.width = this.width * ratio;
      canvas.height = this.height * ratio;
    }
    screen.setTransform(ratio, 0, 0, ratio, 0, 0);
    bufferContext.setTransform(ratio, 0, 0, ratio, 0, 0);

    const style = getComputedStyle(this.element);
    this.colors = {
      paper: style.getPropertyValue("--paper").trim(),
      ink: style.getPropertyValue("--ink").trim(),
      muted: style.getPropertyValue("--ink-muted").trim(),
      critter: style.getPropertyValue("--critter").trim(),
      shade: style.getPropertyValue("--critter-shade").trim(),
      spark: style.getPropertyValue("--spark").trim(),
    };
    const fontFamily = style.getPropertyValue("--font-mono").trim() || "monospace";

    const fontSize = this.width < 640 ? 10 : this.width < 1024 ? 11 : 12;
    this.pixel = this.width < 640 ? 4 : this.width < 1024 ? 5 : 6;
    this.cellWidth = Math.round(fontSize * 0.62 * 10) / 10;
    this.cellHeight = Math.round(fontSize * 1.2);
    this.columns = Math.ceil(this.width / this.cellWidth);
    this.rows = Math.ceil(this.height / this.cellHeight);
    this.groundRow = Math.round(this.rows * (this.width < 640 ? 0.84 : 0.8));
    for (const target of [screen, bufferContext]) {
      target.font = `${fontSize}px ${fontFamily}`;
      target.textBaseline = "top";
    }

    this.random = mulberry32(7);
    this.clearings = this.clearingRects();
    this.paintLandscape();
    this.seedScene();
    this.render();
    this.syncLoop();
  };

  private get groundY(): number {
    return this.groundRow * this.cellHeight;
  }

  private get narrow(): boolean {
    return this.width < 640;
  }

  private get stackX(): number {
    return this.width * (this.narrow ? 0.8 : 0.66);
  }

  // Notes start falling below the hero text, so they never cross it.
  private get noteStartY(): number {
    const textBottom = Math.max(0, ...this.clearings.map((rect) => rect.bottom));
    return Math.min(textBottom + this.cellHeight * 2, this.groundY - this.cellHeight * 4);
  }

  private paintLandscape(): void {
    const context = this.bufferContext;
    if (!context) return;
    context.fillStyle = this.colors.paper;
    context.fillRect(0, 0, this.width, this.height);

    this.zones = new Uint8Array(this.columns * this.rows);
    for (let row = 0; row < this.rows; row++) {
      for (let column = 0; column < this.columns; column++) {
        const zone = this.zoneAt(column, row);
        this.zones[row * this.columns + column] = zone;
        if (zone !== Zone.empty) this.paintCell(column, row, zone);
      }
    }
  }

  // How far a cell sits from the hero text, from 0 (under it) to 1 (clear of it).
  private openness(column: number, row: number): number {
    const x = column * this.cellWidth;
    const y = row * this.cellHeight;
    let keep = 1;
    for (const rect of this.clearings) {
      const dx = Math.max(rect.left - x, 0, x - rect.right);
      const dy = Math.max(rect.top - y, 0, y - rect.bottom);
      keep = Math.min(keep, Math.hypot(dx, dy) / (this.cellHeight * 3));
    }
    return Math.min(keep, 1);
  }

  private zoneAt(column: number, row: number): Zone {
    const random = this.random();
    const ground = this.groundRow;
    const u = column / this.columns;
    const open = this.openness(column, row);

    // A band of floor in front of the shelves, with ragged ends; floorboards below it.
    const edgeNoise = noise(row * 0.7, 3) * 0.05;
    if (row >= ground && row < ground + 4) {
      return u > 0.04 + edgeNoise && u < 0.96 - edgeNoise && random < 0.94
        ? Zone.ground
        : Zone.empty;
    }
    if (row >= ground + 4) return this.floorZone(column, row, random, open);
    return this.libraryZone(column, row, random, open);
  }

  // Rows between the hero text and the floor, which the window and lamps share.
  private get skyRows(): number {
    const textBottom = Math.max(0, ...this.clearings.map((rect) => rect.bottom));
    return Math.max(this.groundRow - textBottom / this.cellHeight - 2, 8);
  }

  // Shelves of glyph books on both sides, around a tall arched window onto the stars.
  private libraryZone(column: number, row: number, random: number, open: number): Zone {
    const u = column / this.columns;
    const half = this.narrow ? 0.3 : 0.2;
    const outside = Math.abs(u - 0.5) - half;

    if (outside > 0) {
      const shelfGap = this.shelfGap;
      const fromGround = this.groundRow - 1 - row;
      const inner = Math.round(this.columns * (u > 0.5 ? 0.5 + half : 0.5 - half));
      if (column === inner || column === inner + (u > 0.5 ? 1 : -1)) {
        return random < 0.95 * open ? Zone.frame : Zone.empty;
      }
      if (fromGround % shelfGap === 0) return random < 0.97 * open ? Zone.shelf : Zone.empty;
      const shelf = Math.floor(fromGround / shelfGap);
      const book = this.bookAt(column, shelf);
      if (!book) return Zone.empty;
      const heightFromShelf = fromGround - shelf * shelfGap;
      return heightFromShelf <= book.height && random < 0.97 * open ? Zone.book : Zone.empty;
    }

    // Lamps hang over the aisle on long cords.
    for (const lampU of this.narrow ? [] : [0.34, 0.66]) {
      const lampColumn = Math.round(this.columns * lampU);
      const lampRow = Math.round(this.groundRow - this.skyRows * 0.62);
      const cordTop = this.groundRow - this.skyRows;
      if (column === lampColumn && row < lampRow && row >= cordTop) {
        return random < 0.8 * open ? Zone.frame : Zone.empty;
      }
      if (column === lampColumn && row === lampRow) return open > 0.5 ? Zone.lamp : Zone.empty;
    }

    const pane = this.windowPane(column, row);
    if (pane === "frame") return open > 0.3 ? Zone.frame : Zone.empty;
    if (pane === "glass") {
      if (this.inMoon(column, row)) return open > 0.3 ? Zone.moon : Zone.empty;
      return random < 0.04 * open ? Zone.dust : Zone.empty;
    }
    return Zone.empty;
  }

  private get shelfGap(): number {
    return this.narrow ? 6 : 7;
  }

  // Each book on a shelf: [height in rows] from a stable hash, with the odd gap.
  private bookAt(column: number, shelf: number): { height: number } | null {
    const span = 2;
    const index = Math.floor(column / span);
    const roll = hash(index, shelf * 13.7);
    if (roll < 0.08) return null;
    if (column % span === span - 1 && roll < 0.5) return null;
    return { height: 3 + Math.floor(hash(index * 3.1, shelf) * 3) };
  }

  // The arched window between the shelves, in cells: [centre column, half-width in columns,
  // top row, the row where the arch meets the straight sides, sill row, crossbar row].
  private get window(): [number, number, number, number, number, number] {
    const center = Math.round(this.columns / 2);
    const half = Math.round((this.width * (this.narrow ? 0.22 : 0.14)) / this.cellWidth);
    const sill = this.groundRow - 2;
    const top = Math.round(this.groundRow - this.skyRows) + 1;
    const archRows = Math.round((half * this.cellWidth) / this.cellHeight);
    const spring = Math.min(top + archRows, sill - 4);
    return [center, half, top, spring, sill, Math.round(spring + (sill - spring) * 0.5)];
  }

  private insideWindow(column: number, row: number): boolean {
    const [center, half, top, spring, sill] = this.window;
    if (row < top || row > sill) return false;
    let reach = half;
    if (row < spring) {
      const t = (spring - row) / Math.max(spring - top, 1);
      reach = half * Math.sqrt(Math.max(0, 1 - t * t));
    }
    return Math.abs(column - center) <= reach;
  }

  private windowPane(column: number, row: number): "frame" | "glass" | null {
    if (!this.insideWindow(column, row)) return null;
    const [center, , , spring, sill, crossbar] = this.window;
    const edge =
      !this.insideWindow(column - 1, row) ||
      !this.insideWindow(column + 1, row) ||
      !this.insideWindow(column, row - 1);
    if (edge || row === sill || column === center) return "frame";
    if (row === crossbar || (row === spring && Math.abs(column - center) > 0)) {
      return row === crossbar ? "frame" : "glass";
    }
    return "glass";
  }

  // A round moon in the upper right pane.
  private inMoon(column: number, row: number): boolean {
    const [center, half, top, spring] = this.window;
    const x = (column - (center + half * 0.5)) * this.cellWidth;
    const y = (row - (top + (spring - top) * 0.85)) * this.cellHeight;
    const radius = Math.max(
      this.cellHeight * 1.6,
      Math.min(half * 0.22 * this.cellWidth, this.cellHeight * 2.6),
    );
    return Math.hypot(x, y) < radius;
  }

  // Floorboards: lines that run from the reader toward the window.
  private floorZone(column: number, row: number, random: number, open: number): Zone {
    const depth = row - this.groundRow - 4;
    const x = (column + 0.5) * this.cellWidth - this.width / 2;
    const spread = 1 + depth * 0.35;
    const board = x / (this.cellWidth * 6 * spread);
    if (Math.abs(board - Math.round(board)) < 0.08 / spread + 0.04) {
      return random < 0.7 * open ? Zone.floor : Zone.empty;
    }
    return random < 0.03 * open ? Zone.dust : Zone.empty;
  }

  private paintCell(column: number, row: number, zone: Zone, glyph?: string): void {
    const context = this.bufferContext;
    if (!context) return;
    const x = column * this.cellWidth;
    const y = row * this.cellHeight;
    context.fillStyle = this.colors.paper;
    context.fillRect(x, y, this.cellWidth, this.cellHeight);
    if (zone === Zone.empty) return;
    const character = glyph ?? this.glyphFor(zone, column, row);
    context.globalAlpha = ALPHA[zone] ?? 1;
    const warm = zone === Zone.moon || zone === Zone.lamp;
    context.fillStyle = warm ? this.colors.spark : this.colors.ink;
    if (character === "█") {
      context.fillRect(x, y, this.cellWidth + 0.5, this.cellHeight + 0.5);
    } else {
      context.fillText(character, x, y);
    }
    context.globalAlpha = 1;
  }

  private glyphFor(zone: Zone, column: number, row: number): string {
    if (zone === Zone.moon) return hash(column, row * 3.7) < 0.14 ? "▓" : "█";
    if (zone === Zone.frame) return this.frameGlyph(column, row);
    if (zone === Zone.book) {
      const shelf = Math.floor((this.groundRow - 1 - row) / this.shelfGap);
      const book = GLYPHS[Zone.book];
      return book[Math.floor(hash(Math.floor(column / 2) * 7.3, shelf * 2.1) * book.length)] ?? "║";
    }
    if (zone === Zone.floor) {
      const x = (column + 0.5) * this.cellWidth - this.width / 2;
      return Math.abs(x) < this.cellWidth ? "|" : x < 0 ? "/" : "\\";
    }
    return pick(GLYPHS[zone], this.random);
  }

  // Window lines: the arch steps with / and \\, sides and the mullion are │, the crossbar ─,
  // the sill ═. Lamp cords are │ too.
  private frameGlyph(column: number, row: number): string {
    if (this.windowPane(column, row) !== "frame") return "│";
    const [center, , , , sill, crossbar] = this.window;
    if (row === sill) return "═";
    const up = this.insideWindow(column, row - 1);
    const left = this.insideWindow(column - 1, row);
    const right = this.insideWindow(column + 1, row);
    if (!up) {
      if (left && right) return column === center ? "┬" : "─";
      return column < center ? "/" : "\\";
    }
    if (row === crossbar)
      return column === center ? "┼" : left && right ? "─" : column < center ? "├" : "┤";
    return "│";
  }

  private clearingRects(): DOMRect[] {
    const origin = this.element.getBoundingClientRect();
    return this.clearingTargets.map((target) => {
      const rect = target.getBoundingClientRect();
      return new DOMRect(rect.left - origin.left, rect.top - origin.top, rect.width, rect.height);
    });
  }

  private seedScene(): void {
    const meadowTop = this.groundY - this.height * 0.22;
    this.motes = Array.from({ length: this.narrow ? 8 : 16 }, () => ({
      x: this.random() * this.width,
      y: meadowTop + this.random() * (this.groundY - meadowTop),
      vx: (this.random() - 0.5) * 8,
      vy: -3 - this.random() * 6,
      glyph: pick(MOTES, this.random),
      alpha: 0.3 + this.random() * 0.5,
    }));
    this.stars = this.seedStars();
    this.notes = [];
    this.sparks = [];
    this.pages = this.reducedMotion.matches ? 3 : 0;
    this.critter.x = this.width * 0.45;
    this.critter.facing = 1;
    this.critter.state = "wander";
    this.critter.target = this.width * 0.52;
    this.critter.hop = null;
    this.sinceNote = 2.5;
    if (this.reducedMotion.matches) {
      this.critter.x = this.stackX - this.pixel * 16;
      this.notes.push({
        x: this.width * (this.narrow ? 0.3 : 0.4),
        y: this.groundY,
        vy: 0,
        word: "ships Friday",
        state: "resting",
      });
    }
    this.updateCount();
  }

  // Twinkling stars, seen through the window's glass.
  private seedStars(): Star[] {
    const count = this.narrow ? 14 : 22;
    const stars: Star[] = [];
    for (let attempt = 0; attempt < count * 12 && stars.length < count; attempt++) {
      const column = Math.floor(this.random() * this.columns);
      const row = Math.floor(this.random() * (this.groundRow - 2));
      const zone = this.zones[row * this.columns + column];
      if (this.openness(column, row) < 1 || zone !== Zone.empty) continue;
      if (this.windowPane(column, row) !== "glass") continue;
      stars.push({
        x: column * this.cellWidth,
        y: row * this.cellHeight,
        phase: this.random() * Math.PI * 2,
        speed: 0.6 + this.random() * 2.2,
        warm: this.random() < 0.18,
      });
    }
    return stars;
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
    this.clock += delta;
    this.flicker();
    this.updateMotes(delta);

    this.sinceNote += delta;
    if (this.sinceNote > 4.5 && this.notes.length < 2) {
      this.sinceNote = 0;
      const span = this.narrow ? 0.6 : 0.4;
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

  // Dust in the air and on the floor shimmers: a few glyphs change each frame.
  private flicker(): void {
    const swaps = Math.ceil((this.columns * this.rows) / 1000);
    for (let i = 0; i < swaps; i++) {
      const index = Math.floor(Math.random() * this.zones.length);
      const zone = this.zones[index] as Zone;
      if (zone !== Zone.dust && zone !== Zone.floor) continue;
      this.paintCell(index % this.columns, Math.floor(index / this.columns), zone);
    }
  }

  private updateMotes(delta: number): void {
    for (const mote of this.motes) {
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
      mote.x += (mote.vx + Math.sin(mote.y * 0.03) * 5) * delta;
      mote.y += mote.vy * delta;
      if (mote.y < this.groundY - this.height * 0.3 || mote.x < -10 || mote.x > this.width + 10) {
        mote.y = this.groundY - Math.random() * 12;
        mote.x = Math.random() * this.width;
      }
    }
  }

  private updateCritter(delta: number): void {
    const critter = this.critter;
    critter.blink = critter.blink > 0 ? critter.blink - delta : Math.random() < 0.004 ? 0.15 : 0;
    critter.landed = Math.max(0, critter.landed - delta);

    // Mid-hop: finish the arc before anything else.
    if (critter.hop) {
      critter.hop.t += delta / HOP_SECONDS;
      const t = Math.min(critter.hop.t, 1);
      critter.x = critter.hop.from + (critter.hop.to - critter.hop.from) * t;
      if (t >= 1) {
        critter.hop = null;
        critter.landed = 0.12;
      }
      return;
    }

    const resting = this.notes.find((note) => note.state === "resting");
    if (critter.state === "wander" && resting) critter.state = "seek";
    if (critter.state === "seek") {
      if (!resting) critter.state = "wander";
      else critter.target = resting.x + (resting.x > critter.x ? -1 : 1) * this.pixel * 9;
    }

    const distance = critter.target - critter.x;
    const moving =
      critter.state === "wander" || critter.state === "seek" || critter.state === "carry";
    if (moving && Math.abs(distance) > 2) {
      if (critter.landed > 0) return;
      critter.facing = distance > 0 ? 1 : -1;
      const reach = this.pixel * (critter.state === "wander" ? 6 : 10);
      critter.hop = {
        from: critter.x,
        to: critter.x + Math.sign(distance) * Math.min(Math.abs(distance), reach),
        t: 0,
      };
      return;
    }

    critter.timer += delta;
    if (critter.state === "wander") {
      if (critter.timer > 1.8) {
        critter.timer = 0;
        critter.target = this.width * (0.3 + Math.random() * 0.4);
      }
    } else if (critter.state === "seek" && resting) {
      critter.facing = resting.x > critter.x ? 1 : -1;
      critter.state = "zap";
      critter.timer = 0;
      const tip = boltTip(critter.x, this.groundY, this.pixel, critter.facing);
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
    } else if (critter.state === "zap" && critter.timer > 0.9) {
      critter.state = "carry";
      critter.timer = 0;
      critter.target = this.stackX - this.pixel * 12 * (critter.x < this.stackX ? 1 : -1);
    } else if (critter.state === "carry") {
      critter.facing = this.stackX > critter.x ? 1 : -1;
      critter.state = "drop";
      critter.timer = 0;
    } else if (critter.state === "drop" && critter.timer > 0.3) {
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
    this.renderStars(context);
    this.renderMotes(context);
    this.renderNotes(context);
    this.renderStack(context);
    this.renderCritter(context);
    this.renderSparks(context);
  }

  // Glyphs part around the pointer, like stepping into tall grass.
  private renderPointerHole(context: CanvasRenderingContext2D): void {
    if (!this.pointer || this.reducedMotion.matches) return;
    context.save();
    context.beginPath();
    context.arc(this.pointer.x, this.pointer.y, 46, 0, Math.PI * 2);
    context.fillStyle = this.colors.paper;
    context.globalAlpha = 0.85;
    context.fill();
    context.restore();
  }

  // Each star breathes between a dot and a four-point spark; the pointer brightens stars near it.
  private renderStars(context: CanvasRenderingContext2D): void {
    for (const star of this.stars) {
      let glow = (Math.sin(this.clock * star.speed + star.phase) + 1) / 2;
      if (this.pointer) {
        const distance = Math.hypot(star.x - this.pointer.x, star.y - this.pointer.y);
        glow = Math.min(1, glow + Math.max(0, 1 - distance / 120));
      }
      const glyph = STAR_GLYPHS[Math.min(STAR_GLYPHS.length - 1, Math.floor(glow * 4))] ?? "·";
      context.fillStyle = star.warm ? this.colors.spark : this.colors.ink;
      context.globalAlpha = 0.35 + glow * 0.65;
      context.fillText(glyph, star.x, star.y);
    }
    context.globalAlpha = 1;
  }

  private renderMotes(context: CanvasRenderingContext2D): void {
    for (const mote of this.motes) {
      context.fillStyle = mote.glyph === "*" ? this.colors.spark : this.colors.ink;
      context.globalAlpha = mote.alpha;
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
    let pose: CritterPose = "stand";
    let lift = 0;
    if (critter.hop) {
      const t = Math.min(critter.hop.t, 1);
      lift = Math.sin(t * Math.PI) * this.pixel * (critter.state === "wander" ? 3 : 5);
      pose = t < 0.12 || t > 0.9 ? "squash" : "air";
    } else if (critter.landed > 0) {
      pose = "squash";
    } else if (critter.state === "zap") {
      pose = Math.floor(critter.timer * 10) % 2 === 0 ? "zap" : "stand";
    }
    drawCritter(context, {
      centerX: critter.x,
      bottom: this.groundY - Math.round(lift),
      pixel: this.pixel,
      pose,
      facing: critter.facing,
      blinking: critter.blink > 0,
      colors: {
        body: this.colors.critter,
        shade: this.colors.shade,
        bolt: this.colors.spark,
        ink: this.colors.ink,
        paper: this.colors.paper,
      },
    });
  }

  private renderSparks(context: CanvasRenderingContext2D): void {
    for (const spark of this.sparks) {
      context.fillStyle = this.colors.ink;
      if (spark.t < 0) {
        context.fillText(spark.glyph, spark.fromX, spark.fromY);
        continue;
      }
      const ease = spark.t * spark.t;
      const x = spark.fromX + (spark.x - spark.fromX) * ease;
      const y = spark.fromY + (spark.y - spark.fromY) * ease - Math.sin(spark.t * Math.PI) * 14;
      context.fillStyle = spark.t > 0.6 ? this.colors.spark : this.colors.ink;
      context.globalAlpha = 1 - spark.t * 0.6;
      context.fillText(spark.glyph, x, y);
    }
    context.globalAlpha = 1;
  }
}
