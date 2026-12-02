import { usePage } from "@inertiajs/react";
import { ConnectAssistant } from "@/components/app/connect-assistant";
import { SettingsLayout } from "@/components/app/settings-layout";
import type { AccountShell, AssistantSetup, SettingsProps } from "@/types";

interface Props extends SettingsProps {
  setup: AssistantSetup;
}

export default function AssistantsSettings() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;

  return (
    <SettingsLayout
      title="Assistants"
      description={`Connect Claude, ChatGPT or another assistant so it can read and save memory in ${account.name}.`}
    >
      <ConnectAssistant setup={props.setup} accountName={account.name} />
    </SettingsLayout>
  );
}
