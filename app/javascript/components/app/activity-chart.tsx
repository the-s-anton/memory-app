import { Bar, BarChart, CartesianGrid, XAxis } from "recharts";
import {
  type ChartConfig,
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
} from "@/components/ui/chart";

const chartConfig = {
  count: { label: "Changes", color: "var(--chart-2)" },
} satisfies ChartConfig;

// Changes per day, from the design system's interactive bar chart.
export function ActivityChart({
  days,
}: {
  days: { date: string; label: string; count: number }[];
}) {
  return (
    <ChartContainer
      id="activity-chart"
      config={chartConfig}
      className="aspect-auto h-48 w-full sm:h-56"
    >
      <BarChart accessibilityLayer data={days} margin={{ left: 0, right: 0 }}>
        <CartesianGrid vertical={false} />
        <XAxis dataKey="label" tickLine={false} axisLine={false} tickMargin={8} minTickGap={24} />
        <ChartTooltip cursor={false} content={<ChartTooltipContent className="w-36" />} />
        <Bar dataKey="count" fill="var(--color-count)" radius={3} />
      </BarChart>
    </ChartContainer>
  );
}
