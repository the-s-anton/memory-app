import { usePage } from "@inertiajs/react";
import { Check, Copy, ListTree } from "lucide-react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Empty,
  EmptyDescription,
  EmptyHeader,
  EmptyMedia,
  EmptyTitle,
} from "@/components/ui/empty";
import { ScrollArea, ScrollBar } from "@/components/ui/scroll-area";
import { useCopy } from "@/hooks/use-copy";
import { AppLayout } from "@/layouts/app-layout";
import type { AccountShell, SharedProps } from "@/types";

interface Props extends SharedProps {
  index: string;
  limit: number;
}

const number = new Intl.NumberFormat();

// What a connected assistant reads before it searches.
export default function MemoryIndexText() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;
  const [copied, copy] = useCopy();

  return (
    <AppLayout
      title="What assistants see"
      breadcrumbs={[
        { label: "Memories", path: account.paths.memories },
        { label: "What assistants see" },
      ]}
    >
      <PageBody>
        <PageHeader
          title="What assistants see"
          description={`The list a connected assistant reads before it searches: one line per page, newest first, up to ${number.format(props.limit)} pages.`}
        />
        {props.index ? (
          <Card className="gap-0 overflow-hidden py-0">
            <CardHeader className="border-b py-3">
              <CardTitle className="text-sm">Page list</CardTitle>
              <CardDescription>{account.name}</CardDescription>
              <CardAction>
                <Button variant="ghost" size="sm" onClick={() => copy(props.index)}>
                  {copied ? <Check /> : <Copy />}
                  {copied ? "Copied" : "Copy"}
                </Button>
              </CardAction>
            </CardHeader>
            <CardContent className="bg-muted/40 p-0">
              <ScrollArea className="max-h-svh">
                <pre id="memory-index" className="p-4 font-mono text-xs leading-relaxed sm:text-sm">
                  {props.index}
                </pre>
                <ScrollBar orientation="horizontal" />
              </ScrollArea>
            </CardContent>
          </Card>
        ) : (
          <Empty className="border border-dashed">
            <EmptyHeader>
              <EmptyMedia variant="icon">
                <ListTree />
              </EmptyMedia>
              <EmptyTitle>Nothing indexed yet</EmptyTitle>
              <EmptyDescription>
                The index is empty until the first memory is saved.
              </EmptyDescription>
            </EmptyHeader>
          </Empty>
        )}
      </PageBody>
    </AppLayout>
  );
}
