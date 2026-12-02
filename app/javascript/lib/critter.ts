// The home page's pixel critter: a small elephant (it never forgets) drawn from string sprites.
// B is its body, D the shaded ear, K the eye; dots are empty. It faces right; draw mirrors it.

export type CritterPose = "stand" | "walk-a" | "walk-b" | "sniff";

export type CritterColors = { body: string; shade: string; eye: string };

// biome-ignore format: one row per line keeps the pixel art readable
const HEAD = [
  ".........BBBBB..",
  "....BBBBBBBBBBB.",
  "..BBBBBBBDDDBBBB",
  ".BBBBBBBBDDDBBKB",
];

const TRUNK_DOWN = ["BBBBBBBBBDDDBBBB", ".BBBBBBBBBDDBBBB", ".BBBBBBBBBBBB.BB"];
const TRUNK_UP = ["BBBBBBBBBDDDBBB.", ".BBBBBBBBBDDBBB.", ".BBBBBBBBBBBB..."];

const LEGS: Record<CritterPose, string[]> = {
  stand: [".BB.BB..BB.BB.BB", ".BB.BB..BB.BB.BB", ".BB.BB..BB.BB..B"],
  "walk-a": [".BB.BB..BB.BB.BB", ".BB.BB..BB.BB.BB", ".BB.....BB.....B"],
  "walk-b": [".BB.BB..BB.BB.BB", ".BB.BB..BB.BB.BB", "....BB.....BB..B"],
  sniff: [".BB.BB..BB.BB...", ".BB.BB..BB.BB...", ".BB.BB..BB.BB..."],
};

export const CRITTER_WIDTH = 16;
export const CRITTER_HEIGHT = 10;
// Where the trunk tip sits while sniffing, in sprite pixels from the top-left (facing right).
export const TRUNK_TIP = { x: 15, y: 0 };

function sprite(pose: CritterPose, blinking: boolean): string[] {
  const head = HEAD.map((row) => (blinking ? row.replace("K", "B") : row));
  if (pose === "sniff") {
    const raised = head.map((row, index) => (index < 2 ? `${row.slice(0, 15)}B` : row));
    return [...raised, ...TRUNK_UP, ...LEGS.sniff];
  }
  return [...head, ...TRUNK_DOWN, ...LEGS[pose]];
}

// Draws the critter with its feet on `bottom`, centred on `centerX`.
export function drawCritter(
  context: CanvasRenderingContext2D,
  options: {
    centerX: number;
    bottom: number;
    pixel: number;
    pose: CritterPose;
    facing: 1 | -1;
    blinking: boolean;
    colors: CritterColors;
  },
): void {
  const { centerX, bottom, pixel, pose, facing, blinking, colors } = options;
  const rows = sprite(pose, blinking);
  const left = Math.round(centerX - (CRITTER_WIDTH * pixel) / 2);
  const top = Math.round(bottom - CRITTER_HEIGHT * pixel);
  rows.forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      const cell = row[x];
      if (cell === "." || cell === undefined) continue;
      context.fillStyle = cell === "K" ? colors.eye : cell === "D" ? colors.shade : colors.body;
      const column = facing === 1 ? x : CRITTER_WIDTH - 1 - x;
      context.fillRect(left + column * pixel, top + y * pixel, pixel, pixel);
    }
  });
}

// The trunk tip's position on the canvas for a sniffing critter.
export function trunkTip(
  centerX: number,
  bottom: number,
  pixel: number,
  facing: 1 | -1,
): { x: number; y: number } {
  const left = centerX - (CRITTER_WIDTH * pixel) / 2;
  const column = facing === 1 ? TRUNK_TIP.x : CRITTER_WIDTH - 1 - TRUNK_TIP.x;
  return {
    x: left + column * pixel + pixel / 2,
    y: bottom - CRITTER_HEIGHT * pixel + TRUNK_TIP.y * pixel,
  };
}
