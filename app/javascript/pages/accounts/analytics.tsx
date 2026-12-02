import { Link, usePage } from "@inertiajs/react";
import { ArrowRight } from "lucide-react";
import { Fragment, type ReactNode } from "react";
import { MetricChart } from "@/components/app/analytics/metric-chart";
import { FilterTabs } from "@/components/app/filter-tabs";
import { InfoTip } from "@/components/app/info-tip";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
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
    changes_path: string;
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
  // The size chart starts on the first recorded day, and needs two of them to draw a line.
  const firstRecorded = props.growth.findIndex((day) => day.pages !== null);
  const growth = firstRecorded < 0 ? [] : props.growth.slice(firstRecorded);
  const grown = growth.length > 1;

  return (
    <AppLayout title="Analytics" breadcrumbs={[{ label: "Analytics" }]}>
      <PageBody>
        <PageHeader
          title="Analytics"
          description="How your memory grows, how your assistants use it and how it stays accurate."
          actions={<FilterTabs label="Period" filters={props.periods} />}
        />

        <div className="grid grid-cols-2 gap-3 sm:gap-4 @5xl/main:grid-cols-4">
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
            tip="Facts on every page right now, not counting the ones a newer fact replaced."
          />
          <StatCard
            id="stat-lookups"
            label="Assistant lookups"
            value={number.format(stats.lookups)}
            tip={`How many times your assistants searched memory or opened a page in ${period}.`}
          />
          <StatCard
            id="stat-hit-rate"
            label="Searches answered"
            value={stats.hit_rate === null ? "No searches" : `${stats.hit_rate}%`}
            tip="The share of searches that found at least one page. A search that finds nothing often means memory doesn't know it yet."
          />
        </div>

        {grown && (
          <MetricChart
            id="growth-chart"
            variant="area"
            title="Growth"
            description="How many pages and facts your memory held each day."
            metrics={[
              { key: "pages", label: "Pages", value: stats.pages },
              { key: "facts", label: "Facts", value: stats.facts },
            ]}
            days={growth}
          />
        )}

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
          />
        ) : (
          <Card id="usage-chart">
            <CardHeader>
              <CardTitle>Assistant activity</CardTitle>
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

        {props.top_pages.length > 0 && (
          <Card id="top-pages">
            <CardHeader>
              <CardTitle className="flex items-center gap-1">
                Most read pages
                <InfoTip label="Most read pages">
                  The pages your assistants open most often.
                </InfoTip>
              </CardTitle>
            </CardHeader>
            <CardContent>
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
            </CardContent>
          </Card>
        )}

        <Card id="accuracy">
          <CardHeader>
            <CardTitle className="flex items-center gap-1">
              Accuracy
              <InfoTip label="Accuracy">
                Every save is checked before it is kept. These are the signs memory stays correct.
              </InfoTip>
            </CardTitle>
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
            <CardTitle className="flex items-center gap-1">
              Upkeep
              <InfoTip label="Upkeep">
                What memory tidied up on its own in {period}, with nobody curating.
              </InfoTip>
            </CardTitle>
          </CardHeader>
          <CardContent>
            <dl className="grid grid-cols-3 items-end gap-4">
              <Count label="Duplicates merged" value={upkeep.merged} />
              <Count label="Old notes retired" value={upkeep.retired} />
              <Count label="Facts forgotten" value={upkeep.forgotten} />
            </dl>
          </CardContent>
          <CardFooter className="flex-wrap justify-between gap-2 text-sm text-muted-foreground">
            <span>
              {upkeep.maintained_ago
                ? `Last nightly check ${upkeep.maintained_ago}.`
                : "The nightly check hasn't run yet."}
            </span>
            <Button variant="ghost" size="sm" className="-mx-2" asChild>
              <Link href={upkeep.changes_path}>
                See what changed
                <ArrowRight />
              </Link>
            </Button>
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
  tip,
}: {
  id: string;
  label: string;
  value: string;
  note?: string;
  tip?: string;
}) {
  return (
    <Card id={id} className="@container/card gap-2 py-4 sm:gap-4 sm:py-6">
      <CardHeader className="px-4 sm:px-6">
        <CardDescription>
          {label}
          {tip && (
            <>
              {" "}
              <InfoTip label={label}>{tip}</InfoTip>
            </>
          )}
        </CardDescription>
        <CardTitle
          className={cn(
            "font-semibold tabular-nums",
            /\d/.test(value) ? "text-2xl @xs/card:text-3xl" : "text-lg @xs/card:text-2xl",
          )}
        >
          {value}
        </CardTitle>
      </CardHeader>
      {note && (
        <CardFooter className="px-4 text-xs text-muted-foreground sm:px-6 sm:text-sm">
          {note}
        </CardFooter>
      )}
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
        <CardTitle className="flex items-center gap-1">
          {title}
          <InfoTip label={title}>{description}</InfoTip>
        </CardTitle>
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
      <div className="flex items-center justify-between gap-4">
        <span className="flex items-center gap-1 text-sm font-medium">
          {label}
          <InfoTip label={label}>{explanation}</InfoTip>
        </span>
        <span className="text-xl font-semibold tabular-nums">{value}</span>
      </div>
      {progress !== undefined && progress !== null && (
        <Progress value={progress} aria-label={label} />
      )}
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
