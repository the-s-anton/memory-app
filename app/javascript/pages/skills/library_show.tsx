import { Form, Link, usePage } from "@inertiajs/react";
import { Check, ExternalLink, Plus } from "lucide-react";
import { PageBody } from "@/components/app/page";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Separator } from "@/components/ui/separator";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, LibrarySkillPage, SharedProps } from "@/types";

interface Props extends SharedProps {
  library_skill: LibrarySkillPage;
  full: boolean;
}

// A library skill before it is added: its steps, where it comes from and its licence.
export default function LibrarySkillShow() {
  const { props } = usePage<Props>();
  const skill = props.library_skill;
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout
      title={skill.name}
      breadcrumbs={[{ label: "Skills", path: account.paths.skills }, { label: skill.name }]}
      actions={<AddAction skill={skill} full={props.full} />}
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
            From the library ·{" "}
            <a
              href={skill.upstream_url}
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-1 underline-offset-4 hover:underline"
            >
              {skill.repository}
              <ExternalLink className="size-3" />
            </a>{" "}
            · {skill.license}
          </p>
        </header>

        <Separator />

        <article
          className="memory-content min-w-0"
          // biome-ignore lint/security/noDangerouslySetInnerHtml: rendered by Commonmarker and sanitized on the server.
          dangerouslySetInnerHTML={{ __html: skill.content_html }}
        />
      </PageBody>
    </AppLayout>
  );
}

function AddAction({ skill, full }: { skill: LibrarySkillPage; full: boolean }) {
  if (skill.skill_path) {
    return (
      <Button variant="secondary" size="sm" asChild>
        <Link href={skill.skill_path}>
          <Check />
          Added
        </Link>
      </Button>
    );
  }

  return (
    <Form action={skill.add_path} method="post">
      {({ processing }) => (
        <>
          <input type="hidden" name="library_name" value={skill.name} />
          <Button type="submit" size="sm" disabled={processing || full}>
            <Plus />
            Add to account
          </Button>
        </>
      )}
    </Form>
  );
}
