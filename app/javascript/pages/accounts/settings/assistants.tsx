import { router, usePage } from "@inertiajs/react";
import { Bot } from "lucide-react";
import { Fragment } from "react";
import { ConnectAssistant } from "@/components/app/connect-assistant";
import { SettingsLayout } from "@/components/app/settings-layout";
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
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader } from "@/components/ui/empty";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemMedia,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import type { AccountShell, AssistantSetup, SettingsProps } from "@/types";

interface Connection {
  id: string;
  name: string;
  reach: string;
  last_used: string;
  revoke_path: string;
}

interface Props extends SettingsProps {
  setup: AssistantSetup;
  connections: Connection[];
}

export default function AssistantsSettings() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;

  return (
    <SettingsLayout
      title="Assistants"
      description={`Connect Claude, ChatGPT or another assistant so it can read and save memory in ${account.name}.`}
    >
      <Card>
        <CardHeader>
          <CardTitle>Connected assistants</CardTitle>
          <CardDescription>
            Assistants you've connected, in any account. Disconnecting one stops it right away.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {props.connections.length > 0 ? (
            <ItemGroup id="connections">
              {props.connections.map((connection, index) => (
                <Fragment key={connection.id}>
                  {index > 0 && <ItemSeparator />}
                  <Item size="sm" className="px-0">
                    <ItemMedia variant="icon">
                      <Bot />
                    </ItemMedia>
                    <ItemContent className="min-w-48">
                      <ItemTitle className="w-full truncate">{connection.name}</ItemTitle>
                      <ItemDescription>
                        {connection.reach}. {connection.last_used}
                      </ItemDescription>
                    </ItemContent>
                    <ItemActions className="ml-auto">
                      <DisconnectButton connection={connection} />
                    </ItemActions>
                  </Item>
                </Fragment>
              ))}
            </ItemGroup>
          ) : (
            <Empty className="border border-dashed p-6">
              <EmptyHeader>
                <EmptyDescription>No assistant is connected yet.</EmptyDescription>
              </EmptyHeader>
            </Empty>
          )}
        </CardContent>
      </Card>
      <ConnectAssistant setup={props.setup} accountName={account.name} />
    </SettingsLayout>
  );
}

function DisconnectButton({ connection }: { connection: Connection }) {
  return (
    <AlertDialog>
      <AlertDialogTrigger asChild>
        <Button variant="ghost" size="sm">
          Disconnect
        </Button>
      </AlertDialogTrigger>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Disconnect {connection.name}?</AlertDialogTitle>
          <AlertDialogDescription>
            It can't read or save memory any more. Connect it again whenever you like.
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Keep it</AlertDialogCancel>
          <AlertDialogAction
            variant="destructive"
            onClick={() => router.delete(connection.revoke_path, { preserveScroll: true })}
          >
            Disconnect
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
