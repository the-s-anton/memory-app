import { Form, Link, usePage } from "@inertiajs/react";
import { Save } from "lucide-react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import { Field, FieldDescription, FieldError, FieldLabel } from "@/components/ui/field";
import { Kbd } from "@/components/ui/kbd";
import { Spinner } from "@/components/ui/spinner";
import { Textarea } from "@/components/ui/textarea";
import { AppLayout } from "@/layouts/app-layout";
import { errorMessage } from "@/lib/utils";
import type { AccountShell, Breadcrumb, MemoryLink, SharedProps } from "@/types";

interface Props extends SharedProps {
  memory: MemoryLink | null;
  body: string;
  kinds: string[];
  action: string;
  method: "post" | "patch";
  cancel_path: string;
}

// Writing a page by hand goes through the same write rules as an assistant's change.
export default function MemoryEditor() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const memory = props.memory;
  const title = memory ? `Edit ${memory.title}` : "New memory";
  const breadcrumbs: Breadcrumb[] = [{ label: "Memories", path: account.paths.memories }];
  if (memory) breadcrumbs.push({ label: memory.title, path: memory.path }, { label: "Edit" });
  else breadcrumbs.push({ label: "New" });

  return (
    <AppLayout title={title} breadcrumbs={breadcrumbs}>
      <PageBody className="mx-auto max-w-3xl">
        <PageHeader
          title={title}
          description="Changes are checked against the write rules like any assistant's, and every save keeps a version you can restore."
        />
        <Form action={props.action} method={props.method} className="flex flex-col gap-4">
          {({ errors, processing }) => {
            const error = errorMessage(errors.body);
            return (
              <>
                <Field data-invalid={error ? true : undefined}>
                  <FieldLabel htmlFor="memory_body">Markdown</FieldLabel>
                  <FieldDescription id="body-help">
                    Frontmatter sets the title, kind ({sentence(props.kinds)}) and aliases. Link
                    pages with <code className="font-mono">[[slug]]</code> or a line such as{" "}
                    <code className="font-mono">- works_at [[acme]]</code>.
                  </FieldDescription>
                  <Textarea
                    id="memory_body"
                    name="memory[body]"
                    defaultValue={props.body}
                    rows={20}
                    required
                    spellCheck
                    aria-describedby="body-help"
                    aria-invalid={error ? true : undefined}
                    className="min-h-96 font-mono text-sm leading-relaxed"
                    onKeyDown={(event) => {
                      if (event.key === "Enter" && (event.metaKey || event.ctrlKey))
                        event.currentTarget.form?.requestSubmit();
                    }}
                  />
                  {error && <FieldError>{error}</FieldError>}
                </Field>
                <div className="flex flex-col-reverse gap-2 sm:flex-row sm:items-center">
                  <Button type="submit" disabled={processing}>
                    {processing ? <Spinner /> : <Save />}
                    Save memory
                  </Button>
                  <Button variant="outline" asChild>
                    <Link href={props.cancel_path}>Cancel</Link>
                  </Button>
                  <p className="hidden text-xs text-muted-foreground sm:ml-auto sm:block">
                    <Kbd>⌘</Kbd> <Kbd>Enter</Kbd> to save
                  </p>
                </div>
              </>
            );
          }}
        </Form>
      </PageBody>
    </AppLayout>
  );
}

function sentence(words: string[]): string {
  return new Intl.ListFormat("en", { type: "disjunction" }).format(words);
}
