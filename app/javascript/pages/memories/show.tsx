import { Link, router, usePage } from "@inertiajs/react";
import { Archive, Download, ExternalLink, History, MoreHorizontal, Pencil } from "lucide-react";
import { Fragment, type MouseEvent, type ReactNode } from "react";
import { MemoryLink } from "@/components/app/memory-link";
import { PageBody } from "@/components/app/page";
import { Alert, AlertDescription, AlertTitle } from "@/components/ui/alert";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemGroup,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import { Separator } from "@/components/ui/separator";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, MemoryItem, MemoryLink as MemoryLinkProps, SharedProps } from "@/types";

interface MemoryPage extends MemoryItem {
  aliases: string[];
  archived: boolean;
  merged_into: MemoryLinkProps | null;
  content_html: string;
  links: { relation: string; memory: MemoryLinkProps }[];
  unresolved_links: { relation: string; slug: string }[];
  backlinks: { relation: string; memory: MemoryLinkProps }[];
  sources: string[];
  paths: { show: string; edit: string; history: string; download: string };
}

interface Props extends SharedProps {
  memory: MemoryPage;
}

// Links between pages are rendered on the server as plain anchors; follow them as Inertia visits.
function followInternalLinks(event: MouseEvent<HTMLElement>) {
  if (
    event.defaultPrevented ||
    event.button !== 0 ||
    event.metaKey ||
    event.ctrlKey ||
    event.shiftKey ||
    event.altKey
  )
    return;
  const anchor = (event.target as HTMLElement).closest("a");
  if (!anchor || anchor.target || anchor.origin !== window.location.origin) return;
  event.preventDefault();
  router.visit(anchor.pathname + anchor.search + anchor.hash);
}

// One page of memory: a single readable Markdown column, with its links and sources below.
export default function MemoryShow() {
  const { props } = usePage<Props>();
  const { memory } = props;
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout
      title={memory.title}
      breadcrumbs={[{ label: "Memories", path: account.paths.memories }, { label: memory.title }]}
    >
      <PageBody className="mx-auto max-w-3xl md:py-8">
        {memory.archived && (
          <Alert>
            <Archive />
            <AlertTitle>{memory.merged_into ? "Merged" : "Archived"}</AlertTitle>
            <AlertDescription>
              {memory.merged_into ? (
                <p>
                  Merged into <MemoryLink memory={memory.merged_into} />. This page is archived; its
                  history shows how it read before.
                </p>
              ) : (
                <p>Assistants no longer see this page; its history shows why.</p>
              )}
            </AlertDescription>
          </Alert>
        )}

        <header className="flex flex-col gap-4">
          <div className="flex items-start justify-between gap-4">
            <div className="min-w-0 space-y-2">
              <Badge variant="outline">{memory.kind_label}</Badge>
              <h1 className="text-3xl font-semibold tracking-tight text-balance">{memory.title}</h1>
            </div>
            <MemoryActions paths={memory.paths} />
          </div>
          <p className="text-sm text-muted-foreground">
            Updated <time dateTime={memory.updated_at}>{memory.updated_ago}</time>
            {memory.aliases.length > 0 && <> · Also known as {sentence(memory.aliases)}</>}
          </p>
        </header>

        <Separator />

        {/* biome-ignore lint/a11y/useKeyWithClickEvents: only reroutes clicks on anchors, which keep their own keyboard behavior. */}
        <article
          className="memory-content min-w-0"
          onClick={followInternalLinks}
          // biome-ignore lint/security/noDangerouslySetInnerHtml: rendered by Commonmarker and sanitized on the server.
          dangerouslySetInnerHTML={{ __html: memory.content_html }}
        />

        <div className="mt-6 flex flex-col gap-4">
          <Section id="links" title="Links" empty="No links yet." count={memory.links.length}>
            {memory.links.map((link) => (
              <LinkRow key={`${link.relation}-${link.memory.path}`} relation={link.relation}>
                <MemoryLink memory={link.memory} />
              </LinkRow>
            ))}
          </Section>
          <Section
            id="backlinks"
            title="Linked from"
            empty="No other page links here."
            count={memory.backlinks.length}
          >
            {memory.backlinks.map((link) => (
              <LinkRow key={`${link.relation}-${link.memory.path}`} relation={link.relation}>
                <MemoryLink memory={link.memory} />
              </LinkRow>
            ))}
          </Section>
          {memory.unresolved_links.length > 0 && (
            <Section
              id="unresolved-links"
              title="Not written yet"
              description="These links resolve once a page with the slug exists."
              count={memory.unresolved_links.length}
            >
              {memory.unresolved_links.map((link) => (
                <LinkRow key={`${link.relation}-${link.slug}`} relation={link.relation}>
                  <code className="rounded bg-muted px-1.5 py-0.5 font-mono text-xs">
                    {link.slug}
                  </code>
                </LinkRow>
              ))}
            </Section>
          )}
          <Section
            id="sources"
            title="Sources"
            empty="No change to this page named a source."
            count={memory.sources.length}
          >
            {memory.sources.map((url) => (
              <Item key={url} size="sm" className="px-0">
                <ItemContent className="min-w-0">
                  <a
                    href={url}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="flex min-w-0 items-center gap-1.5 text-sm underline-offset-4 hover:underline"
                  >
                    <span className="truncate">{url}</span>
                    <ExternalLink className="size-3.5 shrink-0 text-muted-foreground" />
                  </a>
                </ItemContent>
              </Item>
            ))}
          </Section>
        </div>
      </PageBody>
    </AppLayout>
  );
}

function MemoryActions({ paths }: { paths: MemoryPage["paths"] }) {
  return (
    <div className="flex shrink-0 items-center gap-2">
      <Button variant="outline" size="sm" asChild className="hidden sm:inline-flex">
        <Link href={paths.history}>
          <History />
          History
        </Link>
      </Button>
      <Button variant="outline" size="sm" asChild className="hidden sm:inline-flex">
        <a href={paths.download} download>
          <Download />
          Download
        </a>
      </Button>
      <Button size="sm" asChild>
        <Link href={paths.edit}>
          <Pencil />
          Edit
        </Link>
      </Button>
      <DropdownMenu>
        <DropdownMenuTrigger asChild>
          <Button variant="outline" size="icon-sm" className="sm:hidden" aria-label="More actions">
            <MoreHorizontal />
          </Button>
        </DropdownMenuTrigger>
        <DropdownMenuContent align="end">
          <DropdownMenuItem asChild>
            <Link href={paths.history}>
              <History />
              History
            </Link>
          </DropdownMenuItem>
          <DropdownMenuItem asChild>
            <a href={paths.download} download>
              <Download />
              Download
            </a>
          </DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>
    </div>
  );
}

function Section({
  id,
  title,
  description,
  empty,
  count,
  children,
}: {
  id: string;
  title: string;
  description?: string;
  empty?: string;
  count: number;
  children: ReactNode[];
}) {
  return (
    <Card id={id} aria-labelledby={`${id}-heading`} className="gap-2 py-4" role="region">
      <CardHeader className="px-4">
        <CardTitle id={`${id}-heading`} className="flex items-center gap-2 text-base">
          {title}
          {count > 0 && (
            <Badge variant="secondary" className="rounded-full tabular-nums">
              {count}
            </Badge>
          )}
        </CardTitle>
        {description && <CardDescription>{description}</CardDescription>}
      </CardHeader>
      <CardContent className="px-4">
        {count > 0 ? (
          <ItemGroup>
            {children.map((child, index) => (
              // biome-ignore lint/suspicious/noArrayIndexKey: children carry their own keys; this only adds separators.
              <Fragment key={index}>
                {index > 0 && <ItemSeparator />}
                {child}
              </Fragment>
            ))}
          </ItemGroup>
        ) : (
          <p className="text-sm text-muted-foreground">{empty}</p>
        )}
      </CardContent>
    </Card>
  );
}

function LinkRow({ relation, children }: { relation: string; children: ReactNode }) {
  return (
    <Item size="sm" className="px-0">
      <ItemContent className="min-w-0">
        <ItemTitle className="font-normal">{children}</ItemTitle>
      </ItemContent>
      <ItemActions>
        <Badge variant="outline">{relation}</Badge>
      </ItemActions>
    </Item>
  );
}

function sentence(words: string[]): string {
  return new Intl.ListFormat("en", { type: "conjunction" }).format(words);
}
