import { Link } from "@inertiajs/react";
import {
  Archive,
  Ban,
  Clock,
  ExternalLink,
  FileDiff,
  FilePen,
  FilePlus,
  type LucideIcon,
  Merge,
  TextQuote,
} from "lucide-react";
import { Item, ItemContent, ItemDescription, ItemMedia } from "@/components/ui/item";
import { cn } from "@/lib/utils";
import type { Change } from "@/types";

const KIND_ICONS: Record<NonNullable<Change["kind"]>, LucideIcon> = {
  create: FilePlus,
  append: TextQuote,
  edit: FilePen,
  merge: Merge,
  archive: Archive,
};
// What happened, in the words a feed uses: "Created Jane Doe".
const KIND_VERBS: Record<NonNullable<Change["kind"]>, string> = {
  create: "Created",
  append: "Added to",
  edit: "Edited",
  merge: "Merged",
  archive: "Archived",
};

// Every change comes from an assistant unless it says otherwise, so only other origins are named.
const ASSISTANT_ORIGIN = "mcp";

function icon(change: Change): LucideIcon {
  if (change.status === "rejected") return Ban;
  if (change.status === "pending" || !change.kind) return Clock;
  return KIND_ICONS[change.kind];
}

// "Edited Acme" for a saved change; "Turned away a save" or "Checking Acme" otherwise.
function verb(change: Change): string {
  if (change.status === "applied" && change.kind) return KIND_VERBS[change.kind];
  return change.status_label;
}

// One write to memory as a feed row: what happened to which page, why, from where and when.
export function ChangeItem({ change }: { change: Change }) {
  const Icon = icon(change);
  const rejected = change.status === "rejected";

  return (
    <Item size="sm" className="flex-nowrap items-start gap-3 rounded-none px-0 sm:px-2">
      <ItemMedia
        variant="icon"
        className={cn("mt-0.5", rejected && "border-warning/30 bg-warning/10 text-warning")}
      >
        <Icon />
      </ItemMedia>
      <ItemContent className="min-w-0 gap-1">
        <div className="flex items-start justify-between gap-3">
          <p className="min-w-0 text-sm leading-snug">
            <span className={cn("text-muted-foreground", rejected && "text-warning")}>
              {verb(change)}{" "}
            </span>
            {change.memory ? (
              <Link
                href={change.memory.path}
                className="font-medium underline-offset-4 hover:underline"
              >
                {change.memory.title}
              </Link>
            ) : (
              <span className="font-medium">{change.target_slug ?? "a save"}</span>
            )}
          </p>
          <time
            dateTime={change.created_at}
            title={change.created_at}
            className="shrink-0 pt-0.5 text-xs text-muted-foreground tabular-nums"
          >
            {change.created_ago}
          </time>
        </div>
        <ItemDescription className="line-clamp-2">
          {change.reason ?? "Waiting to be written."}
        </ItemDescription>
        {change.submitted && (
          <p className="truncate font-mono text-xs text-muted-foreground">“{change.submitted}”</p>
        )}
        <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-muted-foreground">
          {change.origin !== ASSISTANT_ORIGIN && <span>From {change.origin_label}</span>}
          {change.version_path && (
            <Link
              href={change.version_path}
              className="inline-flex items-center gap-1 hover:text-foreground"
            >
              <FileDiff className="size-3.5" />
              See what changed
            </Link>
          )}
          {change.source_url && change.source_host && (
            <a
              href={change.source_url}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex min-w-0 items-center gap-1 hover:text-foreground"
            >
              <ExternalLink className="size-3.5 shrink-0" />
              <span className="truncate">{change.source_host}</span>
            </a>
          )}
        </div>
      </ItemContent>
    </Item>
  );
}

// A change as one dense dashboard row: what happened to which page, the reason on one line (the
// full text is in the page's history), and when. Opens the version it made, if any.
export function ChangeRow({ change }: { change: Change }) {
  const Icon = icon(change);
  const rejected = change.status === "rejected";
  const href = change.version_path ?? change.memory?.path;
  const content = (
    <>
      <Icon
        className={cn("mt-0.5 size-4 shrink-0 text-muted-foreground", rejected && "text-warning")}
        aria-hidden
      />
      <span className="min-w-0 flex-1">
        <span className="block truncate text-sm">
          <span className={cn("text-muted-foreground", rejected && "text-warning")}>
            {verb(change)}{" "}
          </span>
          <span className="font-medium">
            {change.memory?.title ?? change.target_slug ?? "a save"}
          </span>
        </span>
        <span className="block truncate text-sm text-muted-foreground" title={change.reason ?? ""}>
          {change.reason ?? "Waiting to be written."}
        </span>
      </span>
      <time
        dateTime={change.created_at}
        title={change.created_at}
        className="shrink-0 text-xs text-muted-foreground tabular-nums"
      >
        {change.created_ago}
      </time>
    </>
  );
  const className = "flex items-start gap-3 rounded-md py-2.5 outline-none sm:-mx-2 sm:px-2";

  return href ? (
    <Link
      href={href}
      className={cn(className, "hover:bg-muted/50 focus-visible:ring-3 focus-visible:ring-ring/50")}
    >
      {content}
    </Link>
  ) : (
    <div className={className}>{content}</div>
  );
}
