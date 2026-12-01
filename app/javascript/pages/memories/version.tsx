import { router, usePage } from "@inertiajs/react";
import { RotateCcw } from "lucide-react";
import { useState } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
  AlertDialogTrigger,
} from "@/components/ui/alert-dialog";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Spinner } from "@/components/ui/spinner";
import { AppLayout } from "@/layouts/app-layout";
import { cn } from "@/lib/utils";
import type { AccountShell, MemoryLink, SharedProps } from "@/types";

interface Props extends SharedProps {
  memory: MemoryLink;
  history_path: string;
  version: {
    id: string;
    title: string;
    created_label: string;
    diff: { change: "added" | "removed" | "unchanged"; line: string }[];
  };
  restore_path: string;
}

const LINE_STYLES = {
  added: "bg-emerald-500/10 text-emerald-700 dark:text-emerald-400",
  removed: "bg-destructive/10 text-destructive",
  unchanged: "text-muted-foreground",
} as const;
const LINE_MARKS = { added: "+", removed: "-", unchanged: " " } as const;

export default function MemoryVersion() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const { memory, version } = props;
  const [restoring, setRestoring] = useState(false);

  return (
    <AppLayout
      title={`${version.title} version`}
      breadcrumbs={[
        { label: "Memories", path: account.paths.memories },
        { label: memory.title, path: memory.path },
        { label: "History", path: props.history_path },
        { label: "Version" },
      ]}
    >
      <PageBody className="mx-auto max-w-3xl">
        <PageHeader
          title={version.title}
          description={`As it was before the change on ${version.created_label}.`}
          actions={
            <AlertDialog>
              <AlertDialogTrigger asChild>
                <Button disabled={restoring}>
                  {restoring ? <Spinner /> : <RotateCcw />}
                  Restore this version
                </Button>
              </AlertDialogTrigger>
              <AlertDialogContent>
                <AlertDialogHeader>
                  <AlertDialogTitle>Restore this version?</AlertDialogTitle>
                  <AlertDialogDescription>
                    {memory.title} goes back to how it read here. The current text stays in its
                    history, so you can restore it again.
                  </AlertDialogDescription>
                </AlertDialogHeader>
                <AlertDialogFooter>
                  <AlertDialogCancel>Cancel</AlertDialogCancel>
                  <AlertDialogAction
                    onClick={() =>
                      router.post(
                        props.restore_path,
                        { version_id: version.id },
                        { onStart: () => setRestoring(true), onFinish: () => setRestoring(false) },
                      )
                    }
                  >
                    Restore
                  </AlertDialogAction>
                </AlertDialogFooter>
              </AlertDialogContent>
            </AlertDialog>
          }
        />
        <Card className="gap-0 overflow-hidden py-0">
          <h2 className="border-b px-4 py-3 text-sm font-medium">What the change did</h2>
          <CardContent className="overflow-x-auto bg-muted/40 px-0 py-2">
            <ol id="diff" className="font-mono text-sm">
              {version.diff.map((entry, index) => (
                <li
                  // biome-ignore lint/suspicious/noArrayIndexKey: diff lines repeat; their order is their identity.
                  key={index}
                  className={cn(
                    "flex gap-3 px-4 break-words whitespace-pre-wrap",
                    LINE_STYLES[entry.change],
                  )}
                >
                  <span aria-hidden="true" className="select-none">
                    {LINE_MARKS[entry.change]}
                  </span>
                  {entry.change === "removed" ? (
                    <del className="no-underline">{entry.line}</del>
                  ) : entry.change === "added" ? (
                    <ins className="no-underline">{entry.line}</ins>
                  ) : (
                    <span>{entry.line}</span>
                  )}
                </li>
              ))}
            </ol>
          </CardContent>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
