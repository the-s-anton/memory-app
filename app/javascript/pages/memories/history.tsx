import { Link, usePage } from "@inertiajs/react";
import { ArrowRight } from "lucide-react";
import { Fragment } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader } from "@/components/ui/empty";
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
import type { AccountShell, MemoryLink, SharedProps } from "@/types";

interface Props extends SharedProps {
  memory: MemoryLink;
  changes: {
    id: string;
    kind_label: string;
    origin_label: string;
    created_ago: string;
    created_at: string;
    reason: string;
    version_path: string | null;
  }[];
}

export default function MemoryHistory() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const { memory } = props;

  return (
    <AppLayout
      title={`History of ${memory.title}`}
      breadcrumbs={[
        { label: "Memories", path: account.paths.memories },
        { label: memory.title, path: memory.path },
        { label: "History" },
      ]}
    >
      <PageBody className="mx-auto max-w-3xl">
        <PageHeader
          title={`History of ${memory.title}`}
          description="Every change says where it came from and why. Each one keeps the page as it was before, so you can see what changed and restore it."
        />
        <Card className="py-2">
          <CardContent className="px-4">
            {props.changes.length > 0 ? (
              <ItemGroup id="changes">
                {props.changes.map((change, index) => (
                  <Fragment key={change.id}>
                    {index > 0 && <ItemSeparator />}
                    <Item className="px-0">
                      <ItemContent className="min-w-0">
                        <ItemTitle className="flex-wrap font-normal">
                          <Badge variant="outline">{change.kind_label}</Badge>
                          <span>
                            from {change.origin_label},{" "}
                            <time dateTime={change.created_at} className="text-muted-foreground">
                              {change.created_ago}
                            </time>
                          </span>
                        </ItemTitle>
                        <ItemDescription className="line-clamp-none">
                          {change.reason}
                        </ItemDescription>
                      </ItemContent>
                      {change.version_path && (
                        <ItemActions className="basis-full sm:basis-auto">
                          <Button variant="ghost" size="sm" asChild className="-ml-3 sm:ml-0">
                            <Link href={change.version_path}>
                              See what changed
                              <ArrowRight />
                            </Link>
                          </Button>
                        </ItemActions>
                      )}
                    </Item>
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty>
                <EmptyHeader>
                  <EmptyDescription>No recorded changes yet.</EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
          </CardContent>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
