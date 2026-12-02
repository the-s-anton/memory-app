import { Form, Link, usePage } from "@inertiajs/react";
import { ArrowLeft, ArrowRight, Bot, Info, Plug, Search, X } from "lucide-react";
import { Fragment } from "react";
import { FilterTabs } from "@/components/app/filter-tabs";
import { MemoryLink } from "@/components/app/memory-link";
import { PageBody, PageHeader } from "@/components/app/page";
import { PaginationNav } from "@/components/app/pagination-nav";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import {
  Empty,
  EmptyContent,
  EmptyDescription,
  EmptyHeader,
  EmptyMedia,
  EmptyTitle,
} from "@/components/ui/empty";
import {
  InputGroup,
  InputGroupAddon,
  InputGroupButton,
  InputGroupInput,
} from "@/components/ui/input-group";
import {
  Item,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import { Label } from "@/components/ui/label";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { AppLayout } from "@/layouts/app-layout";
import type {
  AccountShell,
  Filter,
  MemoryItem,
  MemoryLink as MemoryLinkProps,
  Pagination,
  SharedProps,
} from "@/types";

interface SearchResult {
  memory: MemoryItem;
  match_label: string;
  snippet: { text: string; highlight: boolean }[];
  neighbours: { direction: "outgoing" | "incoming"; relation: string; memory: MemoryLinkProps }[];
}

interface Props extends SharedProps {
  query: string;
  query_limit: number;
  kind_filters: Filter[];
  memories?: MemoryItem[];
  pagination?: Pagination;
  search?: { query: string; keyword_only: boolean; results: SearchResult[] };
}

export default function MemoriesIndex() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout
      title={props.search ? `Search: ${props.search.query}` : "Memories"}
      breadcrumbs={[{ label: "Memories" }]}
      actions={
        <Button variant="outline" size="sm" asChild>
          <Link href={account.paths.index}>
            <Bot />
            What assistants see
          </Link>
        </Button>
      }
    >
      <PageBody>
        <PageHeader
          title="Memories"
          description="Every page your assistants have written, newest first."
        />
        {props.search && (
          <SearchForm
            action={account.paths.memories}
            query={props.query}
            limit={props.query_limit}
          />
        )}
        {props.search ? (
          <SearchResults search={props.search} clearPath={account.paths.memories} />
        ) : (
          <MemoryList
            memories={props.memories ?? []}
            pagination={props.pagination}
            filters={props.kind_filters}
            connectPath={account.paths.connect}
          />
        )}
      </PageBody>
    </AppLayout>
  );
}

function SearchForm({ action, query, limit }: { action: string; query: string; limit: number }) {
  return (
    <Form action={action} method="get" role="search" className="w-full">
      <Label htmlFor="memory-search" className="sr-only">
        Search memory
      </Label>
      <InputGroup className="h-10">
        <InputGroupAddon>
          <Search />
        </InputGroupAddon>
        <InputGroupInput
          id="memory-search"
          type="search"
          name="q"
          defaultValue={query}
          maxLength={limit}
          placeholder="Search by keyword or meaning"
          // Changing the query starts a new search; keep the field in sync after a visit.
          key={query}
        />
        <InputGroupAddon align="inline-end">
          <InputGroupButton type="submit" variant="secondary">
            Search
          </InputGroupButton>
        </InputGroupAddon>
      </InputGroup>
    </Form>
  );
}

function MemoryList({
  memories,
  pagination,
  filters,
  connectPath,
}: {
  memories: MemoryItem[];
  pagination?: Pagination;
  filters: Filter[];
  connectPath: string;
}) {
  return (
    <>
      <FilterTabs label="Kind" filters={filters} />
      {memories.length > 0 ? (
        <Card className="overflow-hidden py-0">
          <Table id="memories">
            <TableHeader className="bg-muted/50">
              <TableRow>
                <TableHead className="pl-4">Page</TableHead>
                <TableHead className="hidden w-32 sm:table-cell">Kind</TableHead>
                <TableHead className="hidden w-36 pr-4 text-right md:table-cell">Updated</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {memories.map((memory) => (
                <TableRow key={memory.id} className="relative">
                  <TableCell className="max-w-0 py-3 pl-4 whitespace-normal">
                    <Link
                      href={memory.path}
                      className="font-medium underline-offset-4 after:absolute after:inset-0 hover:underline"
                    >
                      {memory.title}
                    </Link>
                    <p className="mt-0.5 line-clamp-2 text-sm text-muted-foreground sm:line-clamp-1">
                      {memory.summary}
                    </p>
                    <p className="mt-1 text-xs text-muted-foreground sm:hidden">
                      {memory.kind_label} · {memory.updated_ago}
                    </p>
                  </TableCell>
                  <TableCell className="hidden align-top py-3 sm:table-cell">
                    <Badge variant="outline">{memory.kind_label}</Badge>
                  </TableCell>
                  <TableCell className="hidden pr-4 py-3 text-right align-top text-sm text-muted-foreground tabular-nums md:table-cell">
                    <time dateTime={memory.updated_at}>{memory.updated_ago}</time>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </Card>
      ) : (
        <Empty className="border border-dashed">
          <EmptyHeader>
            <EmptyTitle>No pages here yet</EmptyTitle>
            <EmptyDescription>
              Pages appear as your assistants save what they learn.
            </EmptyDescription>
          </EmptyHeader>
          <EmptyContent>
            <Button variant="outline" asChild>
              <Link href={connectPath}>
                <Plug />
                Connect an assistant
              </Link>
            </Button>
          </EmptyContent>
        </Empty>
      )}
      {pagination && <PaginationNav pagination={pagination} />}
    </>
  );
}

function SearchResults({
  search,
  clearPath,
}: {
  search: NonNullable<Props["search"]>;
  clearPath: string;
}) {
  const count = search.results.length;

  return (
    <div className="flex flex-col gap-4">
      <div className="flex items-center justify-between gap-2">
        <p className="text-sm text-muted-foreground">
          {count === 1 ? "1 result" : `${count} results`} for{" "}
          <span className="font-medium text-foreground">“{search.query}”</span>
        </p>
        <Button variant="ghost" size="sm" asChild>
          <Link href={clearPath}>
            <X />
            Clear search
          </Link>
        </Button>
      </div>
      {search.keyword_only && (
        <Alert>
          <Info />
          <AlertTitle>Keyword matches only</AlertTitle>
          <AlertDescription>
            Meaning search is unavailable right now, so these results match your words exactly.
          </AlertDescription>
        </Alert>
      )}
      {count > 0 ? (
        <Card className="py-2">
          <CardContent className="px-4">
            <ItemGroup id="search-results">
              {search.results.map((result, index) => (
                <Fragment key={result.memory.id}>
                  {index > 0 && <ItemSeparator />}
                  <Item className="px-0">
                    <ItemContent className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <ItemTitle>
                          <MemoryLink memory={result.memory} />
                        </ItemTitle>
                        <Badge variant="outline">{result.memory.kind_label}</Badge>
                        <Badge variant="secondary">{result.match_label}</Badge>
                      </div>
                      <ItemDescription className="line-clamp-3 text-pretty">
                        {result.snippet.map((segment, segmentIndex) =>
                          segment.highlight ? (
                            <mark
                              // biome-ignore lint/suspicious/noArrayIndexKey: a snippet's runs never reorder.
                              key={segmentIndex}
                              className="rounded-sm bg-primary/15 px-0.5 text-foreground"
                            >
                              {segment.text}
                            </mark>
                          ) : (
                            // biome-ignore lint/suspicious/noArrayIndexKey: a snippet's runs never reorder.
                            <Fragment key={segmentIndex}>{segment.text}</Fragment>
                          ),
                        )}
                      </ItemDescription>
                      {result.neighbours.length > 0 && (
                        <ul className="mt-1 flex flex-col gap-1 text-xs text-muted-foreground">
                          {result.neighbours.map((neighbour) => (
                            <li
                              key={`${neighbour.direction}-${neighbour.memory.path}`}
                              className="flex items-center gap-1.5"
                            >
                              {neighbour.direction === "outgoing" ? (
                                <>
                                  <ArrowRight className="size-3" />
                                  <span>{neighbour.relation}</span>
                                  <NeighbourLink memory={neighbour.memory} />
                                </>
                              ) : (
                                <>
                                  <ArrowLeft className="size-3" />
                                  <NeighbourLink memory={neighbour.memory} />
                                  <span>{neighbour.relation} this</span>
                                </>
                              )}
                            </li>
                          ))}
                        </ul>
                      )}
                    </ItemContent>
                  </Item>
                </Fragment>
              ))}
            </ItemGroup>
          </CardContent>
        </Card>
      ) : (
        <Empty className="border border-dashed">
          <EmptyHeader>
            <EmptyMedia variant="icon">
              <Search />
            </EmptyMedia>
            <EmptyTitle>No memory matches “{search.query}”</EmptyTitle>
            <EmptyDescription>
              Try fewer words, or describe what the page is about.
            </EmptyDescription>
          </EmptyHeader>
        </Empty>
      )}
    </div>
  );
}

function NeighbourLink({ memory }: { memory: MemoryLinkProps }) {
  return (
    <Link href={memory.path} className="text-foreground underline-offset-4 hover:underline">
      {memory.title}
    </Link>
  );
}
