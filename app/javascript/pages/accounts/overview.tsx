import { Link, usePage } from "@inertiajs/react";
import { ArrowRight, Plus } from "lucide-react";
import { Fragment } from "react";
import { ActivityChart } from "@/components/app/activity-chart";
import { ChangeItem } from "@/components/app/change-item";
import { PageBody, PageHeader } from "@/components/app/page";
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
import { ItemGroup, ItemSeparator } from "@/components/ui/item";
import { AppLayout } from "@/layouts/app-layout";
import { cn } from "@/lib/utils";
import type { AccountShell, Change, SharedProps } from "@/types";

interface Props extends SharedProps {
  stats: { pages: number; sources: number; merged: number; maintained_ago: string | null };
  kind_counts: { kind: string; label: string; count: number; path: string }[];
  activity_days: number;
  daily_counts: { date: string; label: string; count: number }[];
  recent_changes: Change[];
}

const number = new Intl.NumberFormat();

export default function Overview() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const totalChanges = props.daily_counts.reduce((sum, day) => sum + day.count, 0);

  return (
    <AppLayout title={account.name} breadcrumbs={[{ label: "Overview" }]}>
      <PageBody>
        <PageHeader
          title={account.name}
          description={
            account.personal
              ? "Your personal memory. Only you can see it."
              : "Shared memory for everyone in this account."
          }
          actions={
            <Button asChild>
              <Link href={account.paths.new_memory}>
                <Plus />
                New memory
              </Link>
            </Button>
          }
        />

        <div className="grid grid-cols-2 gap-3 sm:gap-4 *:data-[slot=card]:bg-linear-to-t *:data-[slot=card]:from-primary/5 *:data-[slot=card]:to-card *:data-[slot=card]:shadow-xs @5xl/main:grid-cols-4 dark:*:data-[slot=card]:bg-card">
          <StatCard
            id="stat-pages"
            label="Pages"
            value={number.format(props.stats.pages)}
            note="Active pages your assistants can read"
          />
          <StatCard
            id="stat-sources"
            label="Sources"
            value={number.format(props.stats.sources)}
            note="Links that changes were taken from"
          />
          <StatCard
            id="stat-merges"
            label="Merged duplicates"
            value={number.format(props.stats.merged)}
            note="Pages folded into another page"
          />
          <StatCard
            id="stat-maintenance"
            label="Last maintenance"
            value={props.stats.maintained_ago ?? "Not yet"}
            note="Merges duplicates and repairs links nightly"
          />
        </div>

        <Card>
          <CardHeader>
            <CardTitle>Changes</CardTitle>
            <CardDescription>
              {number.format(totalChanges)} {totalChanges === 1 ? "change" : "changes"} in the last{" "}
              {props.activity_days} days, applied or rejected
            </CardDescription>
          </CardHeader>
          <CardContent className="px-2 sm:px-6">
            <ActivityChart days={props.daily_counts} />
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Pages by kind</CardTitle>
            <CardDescription>What your memory is about</CardDescription>
          </CardHeader>
          <CardContent>
            <ul className="flex flex-wrap gap-2">
              {props.kind_counts.map((kind) => (
                <li key={kind.kind}>
                  <Button variant="outline" size="sm" asChild>
                    <Link href={kind.path}>
                      {kind.label}
                      <span className="text-muted-foreground tabular-nums">
                        {number.format(kind.count)}
                      </span>
                    </Link>
                  </Button>
                </li>
              ))}
            </ul>
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Recent changes</CardTitle>
            <CardDescription>Every write says where it came from and why</CardDescription>
            <CardAction>
              <Button variant="ghost" size="sm" asChild>
                <Link href={account.paths.activity}>
                  All activity
                  <ArrowRight />
                </Link>
              </Button>
            </CardAction>
          </CardHeader>
          <CardContent>
            {props.recent_changes.length > 0 ? (
              <ItemGroup id="recent-changes">
                {props.recent_changes.map((change, index) => (
                  <Fragment key={change.id}>
                    {index > 0 && <ItemSeparator />}
                    <ChangeItem change={change} />
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="border">
                <EmptyHeader>
                  <EmptyTitle>Nothing has changed yet</EmptyTitle>
                  <EmptyDescription>
                    Pages are written here or by a connected assistant as you talk.
                  </EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Connect another assistant</CardTitle>
            <CardDescription className="col-start-1">
              Use this memory from Claude, ChatGPT, Claude Code, Cursor and more.
            </CardDescription>
            <CardAction className="col-start-1 row-start-3 mt-2 justify-self-start sm:col-start-2 sm:row-span-2 sm:row-start-1 sm:mt-0 sm:justify-self-end">
              <Button variant="outline" asChild>
                <Link href={account.paths.connect}>Connect</Link>
              </Button>
            </CardAction>
          </CardHeader>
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
            // A time reads as a phrase, so it gets a smaller size than a count.
            /\d/.test(value) && value.length > 6
              ? "text-lg @xs/card:text-2xl"
              : "text-2xl @xs/card:text-3xl",
          )}
        >
          {value}
        </CardTitle>
      </CardHeader>
      <CardFooter className="hidden px-4 text-sm text-muted-foreground sm:flex sm:px-6">
        {note}
      </CardFooter>
    </Card>
  );
}
