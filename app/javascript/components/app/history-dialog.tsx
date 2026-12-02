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

type DiffLine = { change: "added" | "removed" | "unchanged"; line: string };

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
    diff: DiffLine[];
  }[];
}

// Unchanged lines kept around each change; longer unchanged runs fold into one line.
const CONTEXT_LINES = 2;

const LINE_STYLES = {
  added: "bg-emerald-500/10 text-emerald-700 dark:text-emerald-400",
  removed: "bg-destructive/10 text-destructive",
  unchanged: "text-muted-foreground",
} as const;
const LINE_MARKS = { added: "+", removed: "-", unchanged: " " } as const;

type Hunk = DiffLine | { folded: number };

// Only what changed, with a little context: a page is mostly unchanged by any one edit.
function hunks(diff: DiffLine[]): Hunk[] {
  const near = diff.map((_, index) =>
    diff
      .slice(Math.max(0, index - CONTEXT_LINES), index + CONTEXT_LINES + 1)
      .some((line) => line.change !== "unchanged"),
  );
  const result: Hunk[] = [];
  diff.forEach((line, index) => {
    if (line.change !== "unchanged" || near[index]) {
      result.push(line);
      return;
    }
    const last = result[result.length - 1];
    if (last && "folded" in last) last.folded += 1;
    else result.push({ folded: 1 });
  });
  return result;
}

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
              <Diff diff={version.diff} />
            </CollapsibleContent>
          </Collapsible>
        </li>
      ))}
      <li className="px-3 text-sm text-muted-foreground">Created {history.created_label}.</li>
    </ol>
  );
}

function Diff({ diff }: { diff: DiffLine[] }) {
  return (
    <ol className="overflow-x-auto border-t bg-muted/40 py-2 font-mono text-xs leading-5">
      {hunks(diff).map((hunk, index) =>
        "folded" in hunk ? (
          // biome-ignore lint/suspicious/noArrayIndexKey: diff lines repeat; their order is their identity.
          <li key={index} className="px-4 py-1 text-muted-foreground italic">
            {hunk.folded} unchanged {hunk.folded === 1 ? "line" : "lines"}
          </li>
        ) : (
          <li
            // biome-ignore lint/suspicious/noArrayIndexKey: diff lines repeat; their order is their identity.
            key={index}
            className={cn(
              "flex gap-3 px-4 break-words whitespace-pre-wrap",
              LINE_STYLES[hunk.change],
            )}
          >
            <span aria-hidden="true" className="select-none">
              {LINE_MARKS[hunk.change]}
            </span>
            {hunk.change === "removed" ? (
              <del className="no-underline">{hunk.line}</del>
            ) : hunk.change === "added" ? (
              <ins className="no-underline">{hunk.line}</ins>
            ) : (
              <span>{hunk.line}</span>
            )}
          </li>
        ),
      )}
    </ol>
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
