import { usePage } from "@inertiajs/react";
import { Fragment } from "react";
import { ChangeItem } from "@/components/app/change-item";
import { FilterSelect, FilterTabs } from "@/components/app/filter-tabs";
import { PageBody, PageHeader } from "@/components/app/page";
import { PaginationNav } from "@/components/app/pagination-nav";
import { Card, CardContent } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader, EmptyTitle } from "@/components/ui/empty";
import { ItemGroup, ItemSeparator } from "@/components/ui/item";
import { AppLayout } from "@/layouts/app-layout";
import type { Change, Filter, Pagination, SharedProps } from "@/types";

interface Props extends SharedProps {
  changes: Change[];
  pagination: Pagination;
  status_filters: Filter[];
  origin_filters: Filter[];
}

// Every write to memory, applied or rejected, with its reason and source.
export default function Activity() {
  const { props } = usePage<Props>();

  return (
    <AppLayout title="Activity" breadcrumbs={[{ label: "Activity" }]}>
      <PageBody>
        <PageHeader
          title="Activity"
          description="Every write to memory, from connected assistants, the web editor and nightly maintenance. Each one is checked against the write rules, then applied or rejected with its reason."
        />
        <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <FilterTabs label="Status" filters={props.status_filters} />
          <FilterSelect id="origin-filter" label="Origin" filters={props.origin_filters} />
        </div>
        <Card className="py-2">
          <CardContent className="px-4">
            {props.changes.length > 0 ? (
              <ItemGroup id="changes">
                {props.changes.map((change, index) => (
                  <Fragment key={change.id}>
                    {index > 0 && <ItemSeparator />}
                    <ChangeItem change={change} />
                  </Fragment>
                ))}
              </ItemGroup>
            ) : (
              <Empty className="my-2">
                <EmptyHeader>
                  <EmptyTitle>No changes match these filters</EmptyTitle>
                  <EmptyDescription>Try another status or origin.</EmptyDescription>
                </EmptyHeader>
              </Empty>
            )}
          </CardContent>
        </Card>
        <PaginationNav pagination={props.pagination} previousLabel="Newer" nextLabel="Older" />
      </PageBody>
    </AppLayout>
  );
}
