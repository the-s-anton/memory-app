import { Link, usePage } from "@inertiajs/react";
import { ArrowRight } from "lucide-react";
import { Fragment, type ReactNode } from "react";
import { ChangeRow } from "@/components/app/change-item";
import { InfoTip } from "@/components/app/info-tip";
import { PageBody, PageHeader } from "@/components/app/page";
import { Sparkline } from "@/components/app/sparkline";
import { Button } from "@/components/ui/button";
import { Card, CardAction, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
import { ItemGroup, ItemSeparator } from "@/components/ui/item";
import { AppLayout } from "@/layouts/app-layout";
import { cn } from "@/lib/utils";
import type { AccountShell, Change, MemoryItem, SharedProps } from "@/types";

interface Tile {
  key: string;
  label: string;
  value: number;
  note?: string;
  tip: string;
  series: number[];
}

interface Props extends SharedProps {
  stats: { pages: number; maintained_ago: string | null };
  tiles: Tile[];
  days: string[];
  recent_changes: Change[];
  recent_pages: MemoryItem[];
}

const number = new Intl.NumberFormat();
// Turned-away saves are the one number with a status colour; the rest use the primary colour.
const TILE_COLORS: Record<string, string> = { turned_away: "var(--warning)" };

// The homepage, a dashboard: this week's key numbers, what changed lately and the pages touched
// last. Each section links to its full page once; the sidebar holds the rest.
export default function Overview() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const { stats } = props;

  return (
    <AppLayout title="Home" breadcrumbs={[{ label: "Home" }]}>
      <PageBody>
        <PageHeader
          title="Home"
          description={
            <>
              {number.format(stats.pages)} {stats.pages === 1 ? "page" : "pages"}
              {stats.maintained_ago && <> · Tidied up {stats.maintained_ago}</>}
            </>
          }
        />

        <section aria-labelledby="this-week" className="flex flex-col gap-3">
          <div className="flex items-center justify-between gap-4">
            <h2 id="this-week" className="text-sm font-medium text-muted-foreground">
              Last 7 days
            </h2>
            <SectionLink href={account.paths.analytics}>Analytics</SectionLink>
          </div>
          <div id="home-numbers" className="grid grid-cols-2 gap-3 md:gap-4 @3xl/main:grid-cols-4">
            {props.tiles.map((tile) => (
              <Card key={tile.key} className="gap-2 py-4">
                <CardHeader className="gap-1 px-4">
                  <p className="flex items-center gap-1 text-sm text-muted-foreground">
                    {tile.label}
                    <InfoTip label={tile.label}>{tile.tip}</InfoTip>
                  </p>
                  <p className="flex flex-wrap items-baseline gap-x-2 text-2xl font-semibold tabular-nums">
                    {number.format(tile.value)}
                    {tile.note && (
                      <span className="text-xs font-normal text-muted-foreground">{tile.note}</span>
                    )}
                  </p>
                </CardHeader>
                <CardContent className="px-4">
                  <Sparkline
                    values={tile.series}
                    labels={props.days}
                    unit={tile.label.toLowerCase()}
                    color={TILE_COLORS[tile.key]}
                  />
                </CardContent>
              </Card>
            ))}
          </div>
        </section>

        <div className="grid grid-cols-1 items-start gap-4 md:gap-6 @5xl/main:grid-cols-5">
          <ListCard
            id="recent-changes"
            title="Recent changes"
            link={{ label: "All activity", href: account.paths.activity }}
            className="@5xl/main:col-span-3"
            empty="Nothing has changed yet."
          >
            {props.recent_changes.map((change) => (
              <ChangeRow key={change.id} change={change} />
            ))}
          </ListCard>
          <ListCard
            id="recent-pages"
            title="Recently updated"
            link={{ label: "All pages", href: account.paths.memories }}
            className="@5xl/main:col-span-2"
            empty="No pages yet."
          >
            {props.recent_pages.map((memory) => (
              <Link
                key={memory.id}
                href={memory.path}
                className="flex items-baseline gap-3 rounded-md py-2.5 outline-none hover:bg-muted/50 focus-visible:ring-3 focus-visible:ring-ring/50 sm:-mx-2 sm:px-2"
              >
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-sm font-medium">{memory.title}</span>
                  <span className="block truncate text-sm text-muted-foreground">
                    {memory.summary}
                  </span>
                </span>
                <time
                  dateTime={memory.updated_at}
                  className="shrink-0 text-xs text-muted-foreground tabular-nums"
                >
                  {memory.updated_ago}
                </time>
              </Link>
            ))}
          </ListCard>
        </div>
      </PageBody>
    </AppLayout>
  );
}

function SectionLink({
  href,
  className,
  children,
}: {
  href: string;
  className?: string;
  children: ReactNode;
}) {
  return (
    <Button
      variant="ghost"
      size="sm"
      className={cn("-mr-2 text-muted-foreground", className)}
      asChild
    >
      <Link href={href}>
        {children}
        <ArrowRight />
      </Link>
    </Button>
  );
}

function ListCard({
  id,
  title,
  link,
  className,
  empty,
  children,
}: {
  id: string;
  title: string;
  link: { label: string; href: string };
  className?: string;
  empty: string;
  children: ReactNode[];
}) {
  return (
    <Card className={cn("min-w-0", className)}>
      <CardHeader>
        <CardTitle>{title}</CardTitle>
        <CardAction>
          <SectionLink href={link.href} className="-my-2">
            {link.label}
          </SectionLink>
        </CardAction>
      </CardHeader>
      <CardContent>
        {children.length > 0 ? (
          <ItemGroup id={id}>
            {children.map((child, index) => (
              // biome-ignore lint/suspicious/noArrayIndexKey: each child carries its own key.
              <Fragment key={index}>
                {index > 0 && <ItemSeparator />}
                {child}
              </Fragment>
            ))}
          </ItemGroup>
        ) : (
          <Empty className="border">
            <EmptyHeader>
              <EmptyTitle>{empty}</EmptyTitle>
              <EmptyDescription>
                It fills in as your assistants save what they learn.
              </EmptyDescription>
            </EmptyHeader>
          </Empty>
        )}
      </CardContent>
    </Card>
  );
}
