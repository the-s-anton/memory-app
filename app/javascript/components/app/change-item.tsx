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
import { Badge } from "@/components/ui/badge";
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

function icon(change: Change): LucideIcon {
  if (change.status === "rejected") return Ban;
  if (change.status === "pending" || !change.kind) return Clock;
  return KIND_ICONS[change.kind];
}

// One write to memory as a feed row: what happened to which page, why, from where and when.
// Applied is the normal case, so only rejected and pending writes carry a status badge.
export function ChangeItem({ change }: { change: Change }) {
  const Icon = icon(change);
  const rejected = change.status === "rejected";

  return (
    <Item size="sm" className="flex-nowrap items-start gap-3 rounded-none px-0 sm:px-2">
      <ItemMedia
        variant="icon"
        className={cn(
          "mt-0.5",
          rejected && "border-destructive/30 bg-destructive/10 text-destructive",
        )}
      >
        <Icon />
      </ItemMedia>
      <ItemContent className="min-w-0 gap-1">
        <div className="flex items-start justify-between gap-3">
          <p className="min-w-0 text-sm leading-snug">
            {change.status === "applied" && change.kind && (
              <span className="text-muted-foreground">{KIND_VERBS[change.kind]} </span>
            )}
            {change.memory ? (
              <Link
                href={change.memory.path}
                className="font-medium underline-offset-4 hover:underline"
              >
                {change.memory.title}
              </Link>
            ) : (
              <span className="font-medium">{change.target_slug ?? "A new memory"}</span>
            )}
            {change.status !== "applied" && (
              <Badge
                variant="outline"
                className={cn(
                  "ml-2 align-middle",
                  rejected && "border-destructive/30 text-destructive",
                )}
              >
                {change.status_label}
              </Badge>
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
          <span>From {change.origin_label}</span>
          {change.version_path && (
            <Link
              href={change.version_path}
              className="inline-flex items-center gap-1 hover:text-foreground"
            >
              <FileDiff className="size-3.5" />
              See what changed
            </Link>
          )}
          {change.source_url && (
            <a
              href={change.source_url}
              target="_blank"
              rel="noopener noreferrer"
              className="inline-flex min-w-0 items-center gap-1 hover:text-foreground"
            >
              <ExternalLink className="size-3.5 shrink-0" />
              <span className="truncate">{new URL(change.source_url).host}</span>
            </a>
          )}
        </div>
      </ItemContent>
    </Item>
  );
}
