import { router } from "@inertiajs/react";
import { ChevronRight, History } from "lucide-react";
import { useEffect, useState } from "react";
import { Button } from "@/components/ui/button";
import { Collapsible, CollapsibleContent, CollapsibleTrigger } from "@/components/ui/collapsible";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Skeleton } from "@/components/ui/skeleton";
import { cn } from "@/lib/utils";

// A change's diff as the formatted page, rendered and sanitized on the server.
type Block =
  | { change: "added" | "removed" | "unchanged"; html: string }
  | { change: "folded"; lines: number }
  | { change: "section"; label: string };

export interface MemoryHistory {
  open_version: string | null;
  created_label: string;
  versions: {
    id: string;
    kind_label: string;
    origin_label: string | null;
    reason: string | null;
    created_at: string;
    created_ago: string;
    blocks: Block[];
  }[];
}

const BLOCK_STYLES = {
  added: "border-emerald-500 bg-emerald-500/5",
  removed: "border-destructive bg-destructive/5 text-muted-foreground",
  unchanged: "border-transparent",
} as const;
const BLOCK_LABELS = { added: "Added", removed: "Removed", unchanged: null } as const;

// A page's history in a dialog: each change, where it came from and why, and the lines it
// removed and added. The history loads when the dialog first opens.
export function HistoryDialog({ history }: { history?: MemoryHistory }) {
  const [open, setOpen] = useState(Boolean(history?.open_version));
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (!open || history || loading) return;
    router.reload({
      only: ["history"],
      onStart: () => setLoading(true),
      onFinish: () => setLoading(false),
    });
  }, [open, history, loading]);

  return (
    <Dialog open={open} onOpenChange={setOpen}>
      <DialogTrigger asChild>
        <Button variant="outline" size="sm">
          <History />
          History
        </Button>
      </DialogTrigger>
      <DialogContent className="flex max-h-11/12 flex-col gap-0 p-0 sm:max-w-2xl">
        <DialogHeader className="border-b p-4 sm:p-6">
          <DialogTitle>History</DialogTitle>
          <DialogDescription>
            Every change to this page, where it came from and what it changed.
          </DialogDescription>
        </DialogHeader>
        <div className="min-h-0 flex-1 overflow-y-auto p-4 sm:p-6">
          {history ? <Changes history={history} /> : <Loading />}
        </div>
      </DialogContent>
    </Dialog>
  );
}

function Changes({ history }: { history: MemoryHistory }) {
  const firstOpen = history.open_version ?? history.versions[0]?.id;

  return (
    <ol id="history" className="flex flex-col gap-3">
      {history.versions.map((version) => (
        <li key={version.id}>
          <Collapsible defaultOpen={version.id === firstOpen} className="rounded-lg border">
            <CollapsibleTrigger className="group flex w-full items-start gap-3 p-3 text-left">
              <ChevronRight className="mt-0.5 size-4 shrink-0 text-muted-foreground transition-transform group-data-[state=open]:rotate-90" />
              <div className="min-w-0 flex-1">
                <div className="flex items-baseline justify-between gap-3">
                  <span className="text-sm font-medium">
                    {version.kind_label}
                    {version.origin_label && (
                      <span className="font-normal text-muted-foreground">
                        {" "}
                        from {version.origin_label}
                      </span>
                    )}
                  </span>
                  <time
                    dateTime={version.created_at}
                    className="shrink-0 text-xs text-muted-foreground"
                  >
                    {version.created_ago}
                  </time>
                </div>
                {version.reason && (
                  <p className="mt-1 text-sm text-muted-foreground">{version.reason}</p>
                )}
              </div>
            </CollapsibleTrigger>
            <CollapsibleContent>
              <Diff blocks={version.blocks} />
            </CollapsibleContent>
          </Collapsible>
        </li>
      ))}
      <li className="px-3 text-sm text-muted-foreground">Created {history.created_label}.</li>
    </ol>
  );
}

function Diff({ blocks }: { blocks: Block[] }) {
  return (
    <div className="flex flex-col gap-2 border-t p-3">
      {blocks.map((block, index) => {
        // Blocks repeat; their order is their identity.
        const key = index;
        if (block.change === "folded")
          return (
            <p key={key} className="text-xs text-muted-foreground">
              {block.lines} unchanged {block.lines === 1 ? "line" : "lines"}
            </p>
          );
        if (block.change === "section")
          return (
            <p key={key} className="text-xs font-medium text-muted-foreground">
              In {block.label}
            </p>
          );
        const Tag = block.change === "added" ? "ins" : block.change === "removed" ? "del" : "div";
        const label = BLOCK_LABELS[block.change];
        return (
          <Tag
            key={key}
            className={cn(
              "block rounded-r-md border-l-2 px-3 py-2 no-underline",
              BLOCK_STYLES[block.change],
            )}
          >
            {label && (
              <span className="mb-1 block text-xs font-medium text-muted-foreground">{label}</span>
            )}
            <div
              className="memory-content memory-content-compact"
              // biome-ignore lint/security/noDangerouslySetInnerHtml: rendered by Commonmarker and sanitized on the server.
              dangerouslySetInnerHTML={{ __html: block.html }}
            />
          </Tag>
        );
      })}
    </div>
  );
}

function Loading() {
  return (
    <div className="flex flex-col gap-3" role="status" aria-label="Loading history">
      <Skeleton className="h-16 w-full" />
      <Skeleton className="h-16 w-full" />
      <Skeleton className="h-16 w-full" />
    </div>
  );
}
