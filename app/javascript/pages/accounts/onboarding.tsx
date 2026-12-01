import { Link, usePage } from "@inertiajs/react";
import { CopyPromptCard } from "@/components/app/copy-prompt-card";
import { PageBody, PageHeader } from "@/components/app/page";
import {
  Empty,
  EmptyContent,
  EmptyDescription,
  EmptyHeader,
  EmptyMedia,
  EmptyTitle,
} from "@/components/ui/empty";
import { Spinner } from "@/components/ui/spinner";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, Prompt, SharedProps } from "@/types";

const STEPS = [
  "Copy the prompt below and paste it into Claude, ChatGPT or your coding agent.",
  "Your assistant adds the connector, asks you to sign in once, then asks what this memory is for.",
  "Answer a few questions. The first memories it saves appear here.",
];

// Until the account's first page exists: one prompt to connect an assistant, and a live wait.
export default function Onboarding() {
  const { props } = usePage<SharedProps & { prompt: Prompt }>();
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout title={account.name} breadcrumbs={[{ label: "Set up" }]}>
      <PageBody className="mx-auto max-w-2xl">
        <PageHeader
          title={`Set up ${account.name}`}
          description={`${
            account.personal
              ? "Your personal memory. Only you can see it."
              : `Shared memory for everyone in ${account.name}.`
          } Your assistant fills it as you talk; there's nothing to set up by hand.`}
        />
        <ol id="onboarding" className="flex flex-col gap-3 text-sm">
          {STEPS.map((step, index) => (
            <li key={step} className="flex gap-3">
              <span
                aria-hidden="true"
                className="flex size-6 shrink-0 items-center justify-center rounded-full bg-muted text-xs font-medium tabular-nums"
              >
                {index + 1}
              </span>
              <span className="pt-0.5">{step}</span>
            </li>
          ))}
        </ol>
        <CopyPromptCard prompt={props.prompt} accountName={account.name} />
        <Empty role="status" className="border border-dashed">
          <EmptyHeader>
            <EmptyMedia variant="icon">
              <Spinner />
            </EmptyMedia>
            <EmptyTitle>Waiting for the first memory</EmptyTitle>
            <EmptyDescription>This page updates by itself when it arrives.</EmptyDescription>
          </EmptyHeader>
          <EmptyContent>
            <Link
              href={account.paths.new_memory}
              className="text-sm font-medium underline underline-offset-4"
            >
              Write the first page yourself
            </Link>
          </EmptyContent>
        </Empty>
      </PageBody>
    </AppLayout>
  );
}
