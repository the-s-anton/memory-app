import { Link, usePage } from "@inertiajs/react";
import { ArrowRight } from "lucide-react";
import { Fragment } from "react";
import { MemoryLink } from "@/components/app/memory-link";
import { PageBody, PageHeader } from "@/components/app/page";
import { PaginationNav } from "@/components/app/pagination-nav";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader } from "@/components/ui/empty";
import {
  Item,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import { AppLayout } from "@/layouts/app-layout";
import type { MemoryLink as MemoryLinkProps, Pagination, SharedProps } from "@/types";

interface Props extends SharedProps {
  maintained_ago: string | null;
  changes_path: string;
  merges: { id: string; memory: MemoryLinkProps; survivor: MemoryLinkProps; merged_ago: string }[];
  merges_pagination: Pagination;
  decisions: {
    id: string;
    outcome: "merged" | "related" | "distinct";
    outcome_label: string;
    memory: MemoryLinkProps;
    other_memory: MemoryLinkProps;
    reason: string;
  }[];
  decisions_pagination: Pagination;
}

const OUTCOME_VARIANTS = { merged: "default", related: "secondary", distinct: "outline" } as const;

// What nightly maintenance merged and decided, so nobody has to curate.
export default function Maintenance() {
  const { props } = usePage<Props>();

  return (
    <AppLayout title="Maintenance" breadcrumbs={[{ label: "Maintenance" }]}>
      <PageBody>
        <PageHeader
          title="Maintenance"
          description="Each night, maintenance compares pages that look alike, merges true duplicates and repairs links, without anyone curating. Every page it changes keeps the earlier version in its history."
          actions={
            <Button variant="outline" size="sm" asChild>
              <Link href={props.changes_path}>
                See its changes
                <ArrowRight />
              </Link>
            </Button>
          }
        >
          <p className="pt-1 text-sm">
            {props.maintained_ago
              ? `Last run ${props.maintained_ago}.`
              : "Maintenance hasn't run yet. It runs nightly once there are pages."}
          </p>
        </PageHeader>

        <Card>
          <CardHeader>
            <CardTitle>Merged pages</CardTitle>
            <CardDescription>
              Duplicates folded into the page that absorbed them. Links to them now point at the
              survivor.
            </CardDescription>
          </CardHeader>
          <CardContent className="flex flex-col gap-4">
            {props.merges.length > 0 ? (
              <ItemGroup id="merges">
                {props.merges.map((merge, index) => (
                  <Fragment key={merge.id}>
                    {index > 0 && <ItemSeparator />}
                    <Item size="sm" className="px-0">
                      <ItemContent>
                        <ItemTitle className="flex-wrap font-normal">
                          <MemoryLink memory={merge.memory} />
                          <span className="text-muted-foreground">merged into</span>
                          <MemoryLink memory={merge.survivor} />
                        </ItemTitle>
                        <ItemDescription>{merge.merged_ago}</ItemDescription>
                      </ItemContent>
                    </Item>
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="border border-dashed p-6">
                <EmptyHeader>
                  <EmptyDescription>No duplicates merged yet.</EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
            <PaginationNav pagination={props.merges_pagination} />
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Look-alike pages</CardTitle>
            <CardDescription>
              What maintenance decided about pages that looked alike, kept so it doesn't ask again
              until they change.
            </CardDescription>
          </CardHeader>
          <CardContent className="flex flex-col gap-4">
            {props.decisions.length > 0 ? (
              <ItemGroup id="pair-decisions">
                {props.decisions.map((decision, index) => (
                  <Fragment key={decision.id}>
                    {index > 0 && <ItemSeparator />}
                    <Item size="sm" className="px-0">
                      <ItemContent>
                        <ItemTitle className="flex-wrap font-normal">
                          <Badge variant={OUTCOME_VARIANTS[decision.outcome]}>
                            {decision.outcome_label}
                          </Badge>
                          <MemoryLink memory={decision.memory} />
                          <span className="text-muted-foreground">and</span>
                          <MemoryLink memory={decision.other_memory} />
                        </ItemTitle>
                        <ItemDescription className="line-clamp-none">
                          {decision.reason}
                        </ItemDescription>
                      </ItemContent>
                    </Item>
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="border border-dashed p-6">
                <EmptyHeader>
                  <EmptyDescription>No look-alike pages compared yet.</EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
            <PaginationNav pagination={props.decisions_pagination} />
          </CardContent>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
