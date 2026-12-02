import { Area, AreaChart } from "recharts";
import { type ChartConfig, ChartContainer } from "@/components/ui/chart";

// A number's daily trend, small enough to sit under it: no axes, no labels, one colour.
export function Sparkline({
  values,
  color = "var(--primary)",
  label,
}: {
  values: number[];
  color?: string;
  label: string;
}) {
  const config = { value: { label, color } } satisfies ChartConfig;
  const data = values.map((value, index) => ({ index, value }));

  return (
    <ChartContainer config={config} className="aspect-auto h-10 w-full" aria-hidden>
      <AreaChart data={data} margin={{ top: 2, right: 0, bottom: 2, left: 0 }}>
        <defs>
          <linearGradient id={`spark-${label}`} x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stopColor="var(--color-value)" stopOpacity={0.25} />
            <stop offset="100%" stopColor="var(--color-value)" stopOpacity={0} />
          </linearGradient>
        </defs>
        <Area
          dataKey="value"
          type="monotone"
          stroke="var(--color-value)"
          strokeWidth={1.5}
          fill={`url(#spark-${label})`}
          isAnimationActive={false}
        />
      </AreaChart>
    </ChartContainer>
  );
}
