import { usePage } from "@inertiajs/react";
import { CircleCheck } from "lucide-react";
import { ConnectAssistant } from "@/components/app/connect-assistant";
import { PageBody, PageHeader } from "@/components/app/page";
import { Item, ItemContent, ItemDescription, ItemMedia, ItemTitle } from "@/components/ui/item";
import { Spinner } from "@/components/ui/spinner";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, AssistantSetup, SharedProps } from "@/types";

// Until the account's first page exists: connect an assistant, then a live status that moves from
// "waiting for your assistant" to "connected" and, with the first memory, to the dashboard.
export default function Onboarding() {
  const { props } = usePage<SharedProps & { setup: AssistantSetup }>();
  const account = props.shell.account as AccountShell;
  const { setup } = props;

  return (
    <AppLayout title={account.name} breadcrumbs={[{ label: "Set up" }]}>
      <PageBody className="mx-auto max-w-2xl">
        <PageHeader
          title={`Set up ${account.name}`}
          description={
            account.personal
              ? "Your personal memory. Only you can see it. Your AI assistant writes it as you talk; you read it here."
              : `Shared memory for everyone in ${account.name}. Your AI assistant writes it as you talk; you read it here.`
          }
        />
        <ConnectAssistant setup={setup} accountName={account.name} />
        <Item id="connection-status" variant="outline" role="status">
          <ItemMedia variant="icon">
            {setup.connected ? <CircleCheck className="text-primary" /> : <Spinner />}
          </ItemMedia>
          <ItemContent>
            <ItemTitle>
              {setup.connected
                ? `Connected to ${setup.assistant_name}`
                : "Waiting for your assistant to connect"}
            </ItemTitle>
            <ItemDescription>
              {setup.connected
                ? "Now paste the prompt from the last step. Your first memories show up here."
                : "This page updates by itself as soon as it does."}
            </ItemDescription>
          </ItemContent>
        </Item>
      </PageBody>
    </AppLayout>
  );
}
