import { Link } from "@inertiajs/react";
import { ExternalLink, FileDiff } from "lucide-react";
import { Badge } from "@/components/ui/badge";
import { Item, ItemContent, ItemDescription, ItemFooter, ItemTitle } from "@/components/ui/item";
import type { Change } from "@/types";

const STATUS_VARIANTS = {
  applied: "secondary",
  rejected: "destructive",
  pending: "outline",
} as const;

// One write to memory: whether it was applied, to which page, from where, and why.
export function ChangeItem({ change }: { change: Change }) {
  return (
    <Item size="sm" className="items-start rounded-none px-0 sm:px-4">
      <ItemContent className="min-w-0 gap-1.5">
        <ItemTitle className="flex w-full flex-wrap items-center gap-2">
          <Badge variant={STATUS_VARIANTS[change.status]}>{change.status_label}</Badge>
          {change.kind_label && <Badge variant="outline">{change.kind_label}</Badge>}
          {change.memory ? (
            <Link
              href={change.memory.path}
              className="font-medium underline-offset-4 hover:underline"
            >
              {change.memory.title}
            </Link>
          ) : (
            change.target_slug && <code className="font-mono text-xs">{change.target_slug}</code>
          )}
        </ItemTitle>
        <ItemDescription className="line-clamp-none text-foreground">
          {change.reason ?? "Waiting to be written."}
        </ItemDescription>
        {change.submitted && (
          <p className="truncate font-mono text-xs text-muted-foreground">
            Submitted: {change.submitted}
          </p>
        )}
        <ItemFooter className="justify-start gap-x-4 gap-y-1 text-xs text-muted-foreground">
          <span>
            From {change.origin_label},{" "}
            <time dateTime={change.created_at} title={change.created_at}>
              {change.created_ago}
            </time>
          </span>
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
        </ItemFooter>
      </ItemContent>
    </Item>
  );
}
