import { Link, usePage } from "@inertiajs/react";
import { ArrowRight, ChartColumn } from "lucide-react";
import { Fragment, type ReactNode } from "react";
import { ChangeItem } from "@/components/app/change-item";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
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
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, Change, MemoryItem, SharedProps } from "@/types";

interface Props extends SharedProps {
  stats: { pages: number; maintained_ago: string | null };
  recent_pages: MemoryItem[];
  recent_changes: Change[];
}

const number = new Intl.NumberFormat();

// The homepage: what changed lately. Growth, use and accuracy live on Analytics.
export default function Overview() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const { stats } = props;

  return (
    <AppLayout
      title={account.name}
      breadcrumbs={[{ label: "Overview" }]}
      actions={
        <Button variant="outline" size="sm" asChild>
          <Link href={account.paths.analytics}>
            <ChartColumn />
            Analytics
          </Link>
        </Button>
      }
    >
      <PageBody className="mx-auto max-w-3xl">
        <PageHeader
          title={account.name}
          description={
            <>
              {number.format(stats.pages)} {stats.pages === 1 ? "page" : "pages"}
              {stats.maintained_ago && <> · Tidied up {stats.maintained_ago}</>}
            </>
          }
        />

        <Section
          id="recent-changes"
          title="Recent changes"
          description="What your assistants saved, and why"
          link={{ label: "All activity", path: account.paths.activity }}
          empty="Nothing has changed yet."
        >
          {props.recent_changes.map((change) => (
            <ChangeItem key={change.id} change={change} />
          ))}
        </Section>

        <Section
          id="recent-pages"
          title="Recently updated"
          description="Pages your assistants touched last"
          link={{ label: "All pages", path: account.paths.memories }}
          empty="No pages yet."
        >
          {props.recent_pages.map((memory) => (
            <Item key={memory.id} size="sm" className="px-0" asChild>
              <Link href={memory.path}>
                <ItemContent className="min-w-0">
                  <ItemTitle className="truncate">{memory.title}</ItemTitle>
                  <ItemDescription className="line-clamp-1">{memory.summary}</ItemDescription>
                </ItemContent>
                <ItemActions className="flex-col items-end gap-1">
                  <Badge variant="outline">{memory.kind_label}</Badge>
                  <time dateTime={memory.updated_at} className="text-xs text-muted-foreground">
                    {memory.updated_ago}
                  </time>
                </ItemActions>
              </Link>
            </Item>
          ))}
        </Section>
      </PageBody>
    </AppLayout>
  );
}

function Section({
  id,
  title,
  description,
  link,
  empty,
  children,
}: {
  id: string;
  title: string;
  description: string;
  link: { label: string; path: string };
  empty: string;
  children: ReactNode[];
}) {
  return (
    <Card>
      <CardHeader>
        <CardTitle>{title}</CardTitle>
        <CardDescription>{description}</CardDescription>
        <CardAction>
          <Button variant="ghost" size="sm" asChild>
            <Link href={link.path}>
              {link.label}
              <ArrowRight />
            </Link>
          </Button>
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
