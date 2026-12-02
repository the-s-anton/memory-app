import { Link, usePage } from "@inertiajs/react";
import { ArrowRight, ChartColumn } from "lucide-react";
import { Fragment } from "react";
import { ChangeItem } from "@/components/app/change-item";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import { Card, CardAction, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
import { ItemGroup, ItemSeparator } from "@/components/ui/item";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, Change, SharedProps } from "@/types";

interface Props extends SharedProps {
  stats: { pages: number; maintained_ago: string | null };
  recent_changes: Change[];
}

const number = new Intl.NumberFormat();

// The homepage: what changed lately. Pages live on Memories; growth, use and accuracy on Analytics.
export default function Overview() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const { stats, recent_changes: changes } = props;

  return (
    <AppLayout
      title="Home"
      breadcrumbs={[{ label: "Home" }]}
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
          title="Home"
          description={
            <>
              {number.format(stats.pages)} {stats.pages === 1 ? "page" : "pages"}
              {stats.maintained_ago && <> · Tidied up {stats.maintained_ago}</>}
            </>
          }
        />

        <Card>
          <CardHeader>
            <CardTitle>Recent changes</CardTitle>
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
            {changes.length > 0 ? (
              <ItemGroup id="recent-changes">
                {changes.map((change, index) => (
                  <Fragment key={change.id}>
                    {index > 0 && <ItemSeparator />}
                    <ChangeItem change={change} />
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="border">
                <EmptyHeader>
                  <EmptyTitle>Nothing has changed yet.</EmptyTitle>
                  <EmptyDescription>
                    It fills in as your assistants save what they learn.
                  </EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
          </CardContent>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
