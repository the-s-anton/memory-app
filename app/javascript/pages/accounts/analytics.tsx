import { Link, usePage } from "@inertiajs/react";
import { ArrowRight } from "lucide-react";
import { Fragment, type ReactNode } from "react";
import { MetricChart } from "@/components/app/analytics/metric-chart";
import { FilterTabs } from "@/components/app/filter-tabs";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import { Progress } from "@/components/ui/progress";
import { Separator } from "@/components/ui/separator";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { AppLayout } from "@/layouts/app-layout";
import { cn } from "@/lib/utils";
import type { Filter, MemoryLink, SharedProps } from "@/types";

interface Usage {
  searches: number;
  reads: number;
  saves: number;
}

interface Props extends SharedProps {
  days: number;
  periods: Filter[];
  stats: {
    pages: number;
    pages_added: number;
    facts: number;
    lookups: number;
    hit_rate: number | null;
  };
  growth: { date: string; label: string; pages: number | null; facts: number | null }[];
  usage: ({ date: string; label: string } & Usage)[];
  usage_totals: Usage & { missed_searches: number };
  assistants: ({ name: string } & Usage)[];
  members: ({ id: string; name: string } & Usage)[] | null;
  top_pages: (MemoryLink & {
    id: string;
    kind_label: string;
    reads: number;
    last_read_ago: string;
  })[];
  accuracy: {
    saved: number;
    rejected: number;
    kept_rate: number | null;
    reasons: { key: string; label: string; count: number }[];
    facts: number;
    linked_facts: number;
    superseded_facts: number;
    stale_pages: number;
    stale_after_days: number;
    changes_path: string;
  };
  upkeep: {
    merged: number;
    retired: number;
    forgotten: number;
    maintained_ago: string | null;
    maintenance_path: string;
  };
}

const number = new Intl.NumberFormat();

function plural(count: number, one: string, many: string) {
  return `${number.format(count)} ${count === 1 ? one : many}`;
}

function percent(part: number, whole: number) {
  return whole === 0 ? 0 : Math.round((part * 100) / whole);
}

// How an account's memory grows, how assistants use it and how it stays accurate, each chart with
// one plain sentence on what it shows.
export default function Analytics() {
  const { props } = usePage<Props>();
  const { stats, accuracy, upkeep, usage_totals: totals } = props;
  const period = `the last ${props.days} days`;
  const used = totals.searches + totals.reads + totals.saves > 0;

  return (
    <AppLayout title="Analytics" breadcrumbs={[{ label: "Analytics" }]}>
      <PageBody>
        <PageHeader
          title="Analytics"
          description="How your memory grows, how your assistants use it and how it stays accurate."
          actions={<FilterTabs label="Period" filters={props.periods} />}
        />

        <div className="grid grid-cols-2 gap-3 sm:gap-4 *:data-[slot=card]:bg-linear-to-t *:data-[slot=card]:from-primary/5 *:data-[slot=card]:to-card *:data-[slot=card]:shadow-xs @5xl/main:grid-cols-4 dark:*:data-[slot=card]:bg-card">
          <StatCard
            id="stat-pages"
            label="Pages"
            value={number.format(stats.pages)}
            note={`${stats.pages_added >= 0 ? "+" : ""}${number.format(stats.pages_added)} in ${period}`}
          />
          <StatCard
            id="stat-facts"
            label="Facts"
            value={number.format(stats.facts)}
            note="Current facts across all pages"
          />
          <StatCard
            id="stat-lookups"
            label="Lookups"
            value={number.format(stats.lookups)}
            note={`Searches and page reads in ${period}`}
          />
          <StatCard
            id="stat-hit-rate"
            label="Searches answered"
            value={stats.hit_rate === null ? "No searches" : `${stats.hit_rate}%`}
            note="Searches that found at least one page"
          />
        </div>

        <MetricChart
          id="growth-chart"
          variant="area"
          title="Memory size"
          description="How many pages and facts your memory held each day."
          metrics={[
            { key: "pages", label: "Pages", value: stats.pages },
            { key: "facts", label: "Facts", value: stats.facts },
          ]}
          days={props.growth}
        />

        {used ? (
          <MetricChart
            id="usage-chart"
            variant="bar"
            title="Assistant activity"
            description="How often your assistants searched memory, opened a page or saved something new."
            metrics={[
              { key: "searches", label: "Searches", value: totals.searches },
              { key: "reads", label: "Reads", value: totals.reads },
              { key: "saves", label: "Saves", value: totals.saves },
            ]}
            days={props.usage}
            footer={
              totals.searches > 0 &&
              `${plural(totals.searches - totals.missed_searches, "search", "searches")} of ${number.format(totals.searches)} found something. A search that finds nothing often means memory doesn't know it yet.`
            }
          />
        ) : (
          <Card id="usage-chart">
            <CardHeader>
              <CardTitle>Assistant activity</CardTitle>
              <CardDescription>
                How often your assistants searched memory, opened a page or saved something new.
              </CardDescription>
            </CardHeader>
            <CardContent>
              <Empty className="border">
                <EmptyHeader>
                  <EmptyTitle>No assistant activity in {period}</EmptyTitle>
                  <EmptyDescription>
                    Searches, reads and saves appear here as your connected assistants use memory.
                  </EmptyDescription>
                </EmptyHeader>
              </Empty>
            </CardContent>
          </Card>
        )}

        {used && (
          <UsageTable
            id="assistants"
            title="By assistant"
            description="Which assistants used this memory, and how."
            heading="Assistant"
            rows={props.assistants.map((row) => ({ ...row, key: row.name }))}
          />
        )}

        {props.members && used && (
          <UsageTable
            id="members"
            title="By member"
            description="What each person's assistants did in this shared memory."
            heading="Member"
            rows={props.members.map((row) => ({ ...row, key: row.id }))}
          />
        )}

        <Card id="top-pages">
          <CardHeader>
            <CardTitle>Most read pages</CardTitle>
            <CardDescription>The pages your assistants open most often.</CardDescription>
          </CardHeader>
          <CardContent>
            {props.top_pages.length > 0 ? (
              <ItemGroup>
                {props.top_pages.map((page, index) => (
                  <Fragment key={page.id}>
                    {index > 0 && <ItemSeparator />}
                    <Item size="sm" className="px-0">
                      <ItemContent>
                        <ItemTitle>
                          <Link href={page.path} className="hover:underline">
                            {page.title}
                          </Link>
                        </ItemTitle>
                        <ItemDescription>
                          {page.kind_label} · last read {page.last_read_ago}
                        </ItemDescription>
                      </ItemContent>
                      <ItemActions>
                        <Badge variant="secondary" className="tabular-nums">
                          {plural(page.reads, "read", "reads")}
                        </Badge>
                      </ItemActions>
                    </Item>
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="border">
                <EmptyHeader>
                  <EmptyTitle>No page has been read yet</EmptyTitle>
                  <EmptyDescription>
                    Pages show up here once an assistant opens them.
                  </EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
          </CardContent>
        </Card>

        <Card id="accuracy">
          <CardHeader>
            <CardTitle>Accuracy</CardTitle>
            <CardDescription>
              Memory checks every save before keeping it. These are the signs it stays correct.
            </CardDescription>
          </CardHeader>
          <CardContent className="flex flex-col gap-6">
            <Measure
              label="Saves kept"
              value={accuracy.kept_rate === null ? "No saves yet" : `${accuracy.kept_rate}%`}
              progress={accuracy.kept_rate}
              explanation={`${plural(accuracy.saved, "save", "saves")} kept and ${number.format(accuracy.rejected)} turned away in ${period}. Turning away a bad save is how memory stays right.`}
            >
              {accuracy.reasons.length > 0 && (
                <ul id="rejection-reasons" className="flex flex-col gap-2 pt-1 text-sm">
                  {accuracy.reasons.map((reason) => (
                    <li key={reason.key} className="flex items-center justify-between gap-4">
                      <span>{reason.label}</span>
                      <span className="text-muted-foreground tabular-nums">
                        {number.format(reason.count)}
                      </span>
                    </li>
                  ))}
                  <li>
                    <Link
                      href={accuracy.changes_path}
                      className="text-muted-foreground underline-offset-4 hover:underline"
                    >
                      See every turned-away save
                    </Link>
                  </li>
                </ul>
              )}
            </Measure>
            <Separator />
            <Measure
              label="Facts you can check"
              value={`${percent(accuracy.linked_facts, accuracy.facts)}%`}
              progress={
                accuracy.facts === 0 ? null : percent(accuracy.linked_facts, accuracy.facts)
              }
              explanation={`${plural(accuracy.linked_facts, "fact links", "facts link")} to a web page you can open. The other ${number.format(accuracy.facts - accuracy.linked_facts)} name who said them and when.`}
            />
            <Separator />
            <Measure
              label="Outdated facts replaced"
              value={number.format(accuracy.superseded_facts)}
              explanation="Facts a newer fact replaced. They stay on the page, struck through, so you can see what changed."
            />
            <Separator />
            <Measure
              label="Pages not updated lately"
              value={number.format(accuracy.stale_pages)}
              explanation={`Pages nothing has changed in ${accuracy.stale_after_days} days. They may still be right, but are worth a second look.`}
            />
          </CardContent>
        </Card>

        <Card id="upkeep">
          <CardHeader>
            <CardTitle>Upkeep</CardTitle>
            <CardDescription>
              What memory did on its own in {period} to stay tidy, with nobody curating.
            </CardDescription>
            <CardAction>
              <Button variant="ghost" size="sm" asChild>
                <Link href={upkeep.maintenance_path}>
                  Maintenance
                  <ArrowRight />
                </Link>
              </Button>
            </CardAction>
          </CardHeader>
          <CardContent>
            <dl className="grid grid-cols-3 gap-4">
              <Count label="Duplicates merged" value={upkeep.merged} />
              <Count label="Old notes retired" value={upkeep.retired} />
              <Count label="Facts forgotten" value={upkeep.forgotten} />
            </dl>
          </CardContent>
          <CardFooter className="text-sm text-muted-foreground">
            {upkeep.maintained_ago
              ? `Last nightly check ${upkeep.maintained_ago}.`
              : "The nightly check hasn't run yet."}
          </CardFooter>
        </Card>
      </PageBody>
    </AppLayout>
  );
}

function StatCard({
  id,
  label,
  value,
  note,
}: {
  id: string;
  label: string;
  value: string;
  note: string;
}) {
  return (
    <Card id={id} className="@container/card gap-2 py-4 sm:gap-4 sm:py-6">
      <CardHeader className="px-4 sm:px-6">
        <CardDescription>{label}</CardDescription>
        <CardTitle
          className={cn(
            "font-semibold tabular-nums",
            /\d/.test(value) ? "text-2xl @xs/card:text-3xl" : "text-lg @xs/card:text-2xl",
          )}
        >
          {value}
        </CardTitle>
      </CardHeader>
      <CardFooter className="px-4 text-xs text-muted-foreground sm:px-6 sm:text-sm">
        {note}
      </CardFooter>
    </Card>
  );
}

function UsageTable({
  id,
  title,
  description,
  heading,
  rows,
}: {
  id: string;
  title: string;
  description: string;
  heading: string;
  rows: ({ key: string; name: string } & Usage)[];
}) {
  return (
    <Card id={id}>
      <CardHeader>
        <CardTitle>{title}</CardTitle>
        <CardDescription>{description}</CardDescription>
      </CardHeader>
      <CardContent className="px-3 sm:px-6">
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>{heading}</TableHead>
              <TableHead className="text-right">Searches</TableHead>
              <TableHead className="text-right">Reads</TableHead>
              <TableHead className="text-right">Saves</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {rows.map((row) => (
              <TableRow key={row.key}>
                <TableCell className="font-medium">
                  <span className="block max-w-28 truncate sm:max-w-none">{row.name}</span>
                </TableCell>
                <TableCell className="text-right tabular-nums">
                  {number.format(row.searches)}
                </TableCell>
                <TableCell className="text-right tabular-nums">
                  {number.format(row.reads)}
                </TableCell>
                <TableCell className="text-right tabular-nums">
                  {number.format(row.saves)}
                </TableCell>
              </TableRow>
            ))}
          </TableBody>
        </Table>
      </CardContent>
    </Card>
  );
}

function Measure({
  label,
  value,
  progress,
  explanation,
  children,
}: {
  label: string;
  value: string;
  progress?: number | null;
  explanation: string;
  children?: ReactNode;
}) {
  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-baseline justify-between gap-4">
        <span className="text-sm font-medium">{label}</span>
        <span className="text-xl font-semibold tabular-nums">{value}</span>
      </div>
      {progress !== undefined && progress !== null && (
        <Progress value={progress} aria-label={label} />
      )}
      <p className="text-sm text-muted-foreground text-pretty">{explanation}</p>
      {children}
    </div>
  );
}

function Count({ label, value }: { label: string; value: number }) {
  return (
    <div className="flex flex-col gap-1">
      <dt className="text-xs text-muted-foreground sm:text-sm">{label}</dt>
      <dd className="text-2xl font-semibold tabular-nums">{number.format(value)}</dd>
    </div>
  );
}
