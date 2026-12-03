// The home page's pixel critter: a round spark with a lightning-bolt tuft that hops about and
// zaps loose notes into pages. Drawn from string sprites: B body, S its shaded underside,
// W a highlight (paper), K ink (eyes and feet), Y the bolt. It faces right; draw mirrors it.

export type CritterPose = "stand" | "squash" | "air" | "zap";

export type CritterColors = {
  body: string;
  shade: string;
  bolt: string;
  ink: string;
  paper: string;
};

// biome-ignore format: one row per line keeps the pixel art readable
const SPRITES: Record<CritterPose, string[]> = {
  stand: [
    "......YY....",
    ".....YY.....",
    "....YYYY....",
    ".....YY.....",
    "....YY......",
    "...BBBBBB...",
    "..BWWBBBBB..",
    ".BBWBBBBBBB.",
    ".BBBBBKBBKB.",
    ".BBBBBKBBKB.",
    ".SBBBBBBBBS.",
    "..SSSSSSSS..",
    "...KK..KK...",
  ],
  squash: [
    "............",
    "......YY....",
    ".....YY.....",
    "....YYYY....",
    ".....YY.....",
    "....YY......",
    "..BBBBBBBB..",
    ".BWWBBBBBBB.",
    "BBWBBBKBBKBB",
    "BBBBBBKBBKBB",
    ".SBBBBBBBBS.",
    "..SSSSSSSS..",
    "..KKK..KKK..",
  ],
  air: [
    "......YY....",
    ".....YY.....",
    "....YYYY....",
    ".....YY.....",
    "....YY......",
    "...BBBBBB...",
    "..BWWBBBBB..",
    ".BBWBBKBBKB.",
    ".BBBBBKBBKB.",
    ".BBBBBBBBBB.",
    ".SBBBBBBBBS.",
    "..SSSSSSSS..",
    "....K..K....",
  ],
  zap: [
    "..Y...YY..Y.",
    ".....YY.....",
    ".Y..YYYY..Y.",
    ".....YY.....",
    "....YY......",
    "...BBBBBB...",
    "..BWWBBBBB..",
    ".BBWBBBBBBB.",
    ".BBBBBBBBBB.",
    ".BBBBBKBBKB.",
    ".SBBBBBBBBS.",
    "..SSSSSSSS..",
    "...KK..KK...",
  ],
};

export const CRITTER_WIDTH = 12;
export const CRITTER_HEIGHT = 13;
// Where notes fly to while it zaps: the tip of its bolt, in sprite pixels (facing right).
const BOLT_TIP = { x: 6.5, y: 0 };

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
  const fills: Record<string, string> = {
    B: colors.body,
    S: colors.shade,
    W: colors.paper,
    K: colors.ink,
    Y: colors.bolt,
  };
  const left = Math.round(centerX - (CRITTER_WIDTH * pixel) / 2);
  const top = Math.round(bottom - CRITTER_HEIGHT * pixel);
  SPRITES[pose].forEach((row, y) => {
    for (let x = 0; x < row.length; x++) {
      let cell = row[x] ?? ".";
      // A blink keeps only the lower half of each eye.
      if (blinking && cell === "K" && SPRITES[pose][y + 1]?.[x] === "K") {
        cell = "B";
      }
      const fill = fills[cell];
      if (!fill) continue;
      context.fillStyle = fill;
      const column = facing === 1 ? x : CRITTER_WIDTH - 1 - x;
      context.fillRect(left + column * pixel, top + y * pixel, pixel, pixel);
    }
  });
}

// The bolt tip's position on the canvas, where zapped letters fly.
export function boltTip(
  centerX: number,
  bottom: number,
  pixel: number,
  facing: 1 | -1,
): { x: number; y: number } {
  const left = centerX - (CRITTER_WIDTH * pixel) / 2;
  const column = facing === 1 ? BOLT_TIP.x : CRITTER_WIDTH - BOLT_TIP.x;
  return { x: left + column * pixel, y: bottom - CRITTER_HEIGHT * pixel + BOLT_TIP.y * pixel };
}
