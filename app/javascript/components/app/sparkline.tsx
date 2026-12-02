import { useId, useState } from "react";

// The drawing's own units; the SVG stretches them to the card's width.
const WIDTH = 100;
const HEIGHT = 40;
// Room above the highest and below the lowest value so the stroke never touches the edges.
const INSET = 4;

const number = new Intl.NumberFormat();

// A number's daily trend under it: one line and a soft fill, no axes. Plain SVG scaled to its
// box, so it spans the card exactly and never overflows. Hovering or touching it marks the
// nearest day and shows that day's date and value.
export function Sparkline({
  values,
  labels,
  unit,
  color = "var(--primary)",
}: {
  values: number[];
  labels: string[];
  unit: string;
  color?: string;
}) {
  const gradient = useId();
  const [active, setActive] = useState<number | null>(null);
  const max = Math.max(...values);
  const min = Math.min(...values);
  const range = max - min;
  const xAt = (index: number) =>
    values.length > 1 ? (index / (values.length - 1)) * WIDTH : WIDTH / 2;
  const yAt = (value: number) =>
    range === 0 ? HEIGHT - INSET : INSET + (1 - (value - min) / range) * (HEIGHT - 2 * INSET);
  const points = values.map((value, index) => `${xAt(index).toFixed(2)},${yAt(value).toFixed(2)}`);
  const line = `M${points.join(" L")}`;
  const area = `${line} L${WIDTH},${HEIGHT} L0,${HEIGHT} Z`;

  function pick(event: React.PointerEvent<HTMLDivElement>) {
    const box = event.currentTarget.getBoundingClientRect();
    const share = Math.min(Math.max((event.clientX - box.left) / box.width, 0), 1);
    setActive(Math.round(share * (values.length - 1)));
  }

  const left = active === null ? 0 : (xAt(active) / WIDTH) * 100;

  return (
    <div
      className="relative h-10 w-full touch-none"
      onPointerMove={pick}
      onPointerDown={pick}
      onPointerLeave={() => setActive(null)}
    >
      <svg
        viewBox={`0 0 ${WIDTH} ${HEIGHT}`}
        preserveAspectRatio="none"
        className="block size-full"
        aria-hidden
      >
        <defs>
          <linearGradient id={gradient} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor={color} stopOpacity={0.2} />
            <stop offset="100%" stopColor={color} stopOpacity={0} />
          </linearGradient>
        </defs>
        <path d={area} fill={`url(#${gradient})`} stroke="none" />
        <path
          d={line}
          fill="none"
          stroke={color}
          strokeWidth={1.5}
          strokeLinejoin="round"
          strokeLinecap="round"
          vectorEffect="non-scaling-stroke"
        />
      </svg>
      {active !== null && (
        <>
          <span
            className="pointer-events-none absolute size-2 -translate-x-1/2 -translate-y-1/2 rounded-full ring-2 ring-card"
            style={{
              left: `${left}%`,
              top: `${(yAt(values[active] as number) / HEIGHT) * 100}%`,
              background: color,
            }}
          />
          <span
            role="status"
            className="pointer-events-none absolute bottom-full z-10 mb-2 whitespace-nowrap rounded-md border bg-popover px-2 py-1 text-xs text-popover-foreground shadow-md"
            style={{
              left: `${left}%`,
              transform: `translateX(-${left}%)`,
            }}
          >
            <span className="text-muted-foreground">{labels[active]}</span>{" "}
            <span className="font-medium tabular-nums">
              {number.format(values[active] as number)} {unit}
            </span>
          </span>
        </>
      )}
    </div>
  );
}
