import { usePage } from "@inertiajs/react";
import { Download } from "lucide-react";
import { SettingsLayout } from "@/components/app/settings-layout";
import { Button } from "@/components/ui/button";
import { Card, CardAction, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import type { SettingsProps } from "@/types";

interface Props extends SettingsProps {
  download_path: string;
}

export default function DataSettings() {
  const { props } = usePage<Props>();

  return (
    <SettingsLayout title="Data" description="Take your memory with you whenever you like.">
      <Card id="export">
        <CardHeader>
          <CardTitle>Download everything</CardTitle>
          <CardDescription className="col-start-1">
            Every page and skill as a Markdown file, with their earlier versions and a log of every
            change, in one zip. The files are plain Markdown and CSV, so they open anywhere.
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
    </SettingsLayout>
  );
}
