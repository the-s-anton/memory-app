import { usePage } from "@inertiajs/react";
import { Download } from "lucide-react";
import { ConnectAssistant } from "@/components/app/connect-assistant";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import { Card, CardAction, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, AssistantSetup, SharedProps } from "@/types";

interface Props extends SharedProps {
  setup: AssistantSetup;
  download_path: string;
}

export default function Settings() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;

  return (
    <AppLayout title="Settings" breadcrumbs={[{ label: "Settings" }]}>
      <PageBody className="max-w-4xl">
        <PageHeader
          title="Settings"
          description={`How assistants reach ${account.name}, and how to take its pages with you.`}
        />
        <ConnectAssistant setup={props.setup} accountName={account.name} />
        <Card id="export">
          <CardHeader>
            <CardTitle>Download all pages</CardTitle>
            <CardDescription className="col-start-1">
              Every active page as a Markdown file, in one zip. The files are plain Markdown, so
              they open in any editor.
            </CardDescription>
            <CardAction className="col-start-1 row-start-3 mt-2 justify-self-start sm:col-start-2 sm:row-span-2 sm:row-start-1 sm:mt-0 sm:justify-self-end">
              {/* A file download, not an Inertia visit. */}
              <Button variant="outline" asChild>
                <a href={props.download_path} download>
                  <Download />
                  Download all
                </a>
              </Button>
            </CardAction>
          </CardHeader>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
