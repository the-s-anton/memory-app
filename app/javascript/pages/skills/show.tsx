import { router, usePage } from "@inertiajs/react";
import { Download, Trash2 } from "lucide-react";
import { HistoryDialog, type MemoryHistory } from "@/components/app/history-dialog";
import { PageBody } from "@/components/app/page";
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
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Separator } from "@/components/ui/separator";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, SharedProps, SkillPage } from "@/types";

interface Props extends SharedProps {
  skill: SkillPage;
  history?: MemoryHistory;
}

// One skill: its instructions in a single readable column, as assistants receive them.
export default function SkillShow() {
  const { props } = usePage<Props>();
  const { skill } = props;
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout
      title={skill.name}
      breadcrumbs={[{ label: "Skills", path: account.paths.skills }, { label: skill.name }]}
      actions={
        <>
          <HistoryDialog history={props.history} />
          <Button variant="outline" size="sm" asChild>
            {/* A file download, so a plain link rather than an Inertia visit. */}
            <a href={skill.download_path} download>
              <Download />
              <span className="sr-only sm:not-sr-only">SKILL.md</span>
            </a>
          </Button>
          <RemoveDialog name={skill.name} accountName={account.name} path={skill.destroy_path} />
        </>
      }
    >
      <PageBody className="mx-auto max-w-3xl md:py-8">
        <header className="flex flex-col gap-4">
          <div className="min-w-0 space-y-2">
            <Badge variant="outline">{skill.category_label}</Badge>
            <h1 className="font-mono text-3xl font-semibold tracking-tight break-words">
              {skill.name}
            </h1>
            <p className="text-pretty text-muted-foreground">{skill.description}</p>
          </div>
          <p className="text-sm text-muted-foreground">
            {skill.source_url ? (
              <>
                Imported from{" "}
                <a
                  href={skill.source_url}
                  target="_blank"
                  rel="noreferrer"
                  className="break-all text-foreground underline underline-offset-4 hover:text-foreground/80"
                >
                  {sourceLabel(skill.source_url)}
                </a>
                {skill.license && <> · {skill.license}</>}
              </>
            ) : (
              "Saved by an assistant"
            )}
            {skill.creator && <> · Added by {skill.creator}</>} · Updated{" "}
            <time dateTime={skill.updated_at}>{skill.updated_ago}</time>
          </p>
        </header>

        <Separator />

        <article
          className="memory-content min-w-0"
          // biome-ignore lint/security/noDangerouslySetInnerHtml: rendered by Commonmarker and sanitized on the server.
          dangerouslySetInnerHTML={{ __html: skill.content_html }}
        />

        <p className="text-sm text-muted-foreground">
          To change these steps, ask your assistant to adapt the {skill.name} skill and save it to{" "}
          {account.name}.
        </p>
      </PageBody>
    </AppLayout>
  );
}

// A source link as its host and path, without the protocol.
function sourceLabel(url: string): string {
  const { host, pathname } = new URL(url);
  return host + pathname;
}

function RemoveDialog({
  name,
  accountName,
  path,
}: {
  name: string;
  accountName: string;
  path: string;
}) {
  return (
    <AlertDialog>
      <AlertDialogTrigger asChild>
        <Button variant="outline" size="sm">
          <Trash2 />
          <span className="sr-only sm:not-sr-only">Remove</span>
        </Button>
      </AlertDialogTrigger>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Remove {name}?</AlertDialogTitle>
          <AlertDialogDescription>
            Assistants of everyone in {accountName} stop seeing this skill.
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Keep</AlertDialogCancel>
          <AlertDialogAction variant="destructive" onClick={() => router.delete(path)}>
            Remove
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
