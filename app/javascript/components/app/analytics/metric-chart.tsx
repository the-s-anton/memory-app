import { useState } from "react";
import { Area, AreaChart, Bar, BarChart, CartesianGrid, XAxis, YAxis } from "recharts";
import { InfoTip } from "@/components/app/info-tip";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import {
  type ChartConfig,
  ChartContainer,
  ChartTooltip,
  ChartTooltipContent,
} from "@/components/ui/chart";
import { cn } from "@/lib/utils";

export interface Metric<Key extends string> {
  key: Key;
  label: string;
  // What the header shows for the metric: a total over the period or the latest value.
  value: number;
}

type Day<Key extends string> = { date: string; label: string } & Record<Key, number | null>;

const number = new Intl.NumberFormat();

// The design system's interactive chart: a card whose header switches between metrics, each
// with its headline number, above one series drawn as bars (per day) or an area (a running size).
export function MetricChart<Key extends string>({
  id,
  title,
  description,
  metrics,
  days,
  variant,
  footer,
}: {
  id: string;
  title: string;
  description: string;
  metrics: Metric<Key>[];
  days: Day<Key>[];
  variant: "bar" | "area";
  footer?: React.ReactNode;
}) {
  const [active, setActive] = useState<Key>(metrics[0]?.key as Key);
  const config = Object.fromEntries(
    metrics.map((metric) => [metric.key, { label: metric.label, color: "var(--primary)" }]),
  ) satisfies ChartConfig;

  return (
    <Card id={id} className="gap-0 py-0">
      <CardHeader className="flex flex-col items-stretch gap-0 border-b p-0! @3xl/main:flex-row">
        <div className="flex flex-1 flex-col justify-center gap-1 px-4 pt-4 pb-3 sm:px-6 sm:py-5">
          <CardTitle className="flex items-center gap-1">
            {title}
            <InfoTip label={title}>{description}</InfoTip>
          </CardTitle>
        </div>
        <div className="flex">
          {metrics.map((metric) => (
            <button
              key={metric.key}
              type="button"
              data-active={active === metric.key}
              aria-pressed={active === metric.key}
              onClick={() => setActive(metric.key)}
              className={cn(
                "flex flex-1 flex-col justify-center gap-1 border-t px-4 py-3 text-left transition-colors",
                "not-first:border-l hover:bg-muted/30 data-[active=true]:bg-muted/50",
                "@3xl/main:border-t-0 @3xl/main:border-l sm:px-6 @3xl/main:py-5",
              )}
            >
              <span className="text-xs text-muted-foreground">{metric.label}</span>
              <span className="text-lg leading-none font-semibold tabular-nums sm:text-2xl">
                {number.format(metric.value)}
              </span>
            </button>
          ))}
        </div>
      </CardHeader>
      <CardContent className="px-2 pt-4 pb-2 sm:px-6 sm:pt-6">
        <ChartContainer config={config} className="aspect-auto h-48 w-full sm:h-60">
          {variant === "bar" ? (
            <BarChart accessibilityLayer data={days} margin={{ left: 0, right: 0 }}>
              <CartesianGrid vertical={false} />
              <XAxis
                dataKey="label"
                tickLine={false}
                axisLine={false}
                tickMargin={8}
                minTickGap={24}
              />
              <ChartTooltip cursor={false} content={<ChartTooltipContent className="w-36" />} />
              <Bar dataKey={active} fill={`var(--color-${active})`} radius={3} />
            </BarChart>
          ) : (
            <AreaChart accessibilityLayer data={days} margin={{ left: 0, right: 0, top: 4 }}>
              <defs>
                <linearGradient id={`${id}-fill`} x1="0" y1="0" x2="0" y2="1">
                  <stop offset="5%" stopColor={`var(--color-${active})`} stopOpacity={0.4} />
                  <stop offset="95%" stopColor={`var(--color-${active})`} stopOpacity={0.05} />
                </linearGradient>
              </defs>
              <CartesianGrid vertical={false} />
              <XAxis
                dataKey="label"
                tickLine={false}
                axisLine={false}
                tickMargin={8}
                minTickGap={24}
              />
              <YAxis hide domain={[0, "auto"]} />
              <ChartTooltip cursor={false} content={<ChartTooltipContent className="w-36" />} />
              <Area
                dataKey={active}
                type="monotone"
                fill={`url(#${id}-fill)`}
                stroke={`var(--color-${active})`}
                strokeWidth={2}
                connectNulls={false}
              />
            </AreaChart>
          )}
        </ChartContainer>
      </CardContent>
      {footer && (
        <div className="border-t px-4 py-3 text-sm text-muted-foreground sm:px-6">{footer}</div>
      )}
    </Card>
  );
}
