import { router, usePage } from "@inertiajs/react";
import { Bot } from "lucide-react";
import { Fragment, useState } from "react";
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
import { Checkbox } from "@/components/ui/checkbox";
import {
  Dialog,
  DialogClose,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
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
import { Label } from "@/components/ui/label";
import type { AccountShell, AssistantSetup, SettingsProps } from "@/types";

interface Connection {
  id: string;
  name: string;
  reach: string;
  last_used: string;
  // Present for assistants connected at the person-wide URL, which can be narrowed to some
  // accounts; an assistant connected to one account's URL keeps that account.
  chosen_account_ids: string[] | null;
  update_path: string | null;
  revoke_path: string;
}

interface AccountChoice {
  id: string;
  name: string;
}

interface Props extends SettingsProps {
  setup: AssistantSetup;
  connections: Connection[];
  accounts: AccountChoice[];
}

export default function AssistantsSettings() {
  const { props } = usePage<Props>();
  const account = props.shell.account as AccountShell;

  return (
    <SettingsLayout
      title="Assistants"
      description={`Connect Claude, ChatGPT or another assistant so it can read and save memory in ${account.name}.`}
    >
      {props.connections.length > 0 && (
        <Card>
          <CardHeader>
            <CardTitle>Connected assistants</CardTitle>
            <CardDescription>
              Assistants you've connected, in any account. Disconnecting one stops it right away.
            </CardDescription>
          </CardHeader>
          <CardContent>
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
                      {connection.update_path && connection.chosen_account_ids && (
                        <AccountsButton
                          name={connection.name}
                          path={connection.update_path}
                          chosen={connection.chosen_account_ids}
                          accounts={props.accounts}
                        />
                      )}
                      <DisconnectButton connection={connection} />
                    </ItemActions>
                  </Item>
                </Fragment>
              ))}
            </ItemGroup>
          </CardContent>
        </Card>
      )}
      <ConnectAssistant setup={props.setup} accountName={account.name} />
    </SettingsLayout>
  );
}

function AccountsButton({
  name,
  path,
  chosen,
  accounts,
}: {
  name: string;
  path: string;
  chosen: string[];
  accounts: AccountChoice[];
}) {
  const [open, setOpen] = useState(false);
  const [ticked, setTicked] = useState<string[]>(chosen);
  const [saving, setSaving] = useState(false);

  const toggle = (id: string, checked: boolean) =>
    setTicked((current) => (checked ? [...current, id] : current.filter((other) => other !== id)));

  return (
    <Dialog
      open={open}
      onOpenChange={(next) => {
        setOpen(next);
        if (next) setTicked(chosen);
      }}
    >
      <DialogTrigger asChild>
        <Button variant="ghost" size="sm">
          Accounts
        </Button>
      </DialogTrigger>
      <DialogContent>
        <DialogHeader>
          <DialogTitle>Accounts {name} can reach</DialogTitle>
          <DialogDescription>
            With every box ticked, accounts you join later are included too.
          </DialogDescription>
        </DialogHeader>
        <div className="flex flex-col rounded-lg border">
          {accounts.map((account, index) => (
            <Label
              key={account.id}
              htmlFor={`reach_${account.id}`}
              className={`flex min-h-11 cursor-pointer items-center gap-3 px-4 py-2 ${index > 0 ? "border-t" : ""}`}
            >
              <Checkbox
                id={`reach_${account.id}`}
                checked={ticked.includes(account.id)}
                onCheckedChange={(checked) => toggle(account.id, checked === true)}
              />
              <span className="min-w-0 flex-1 truncate">{account.name}</span>
            </Label>
          ))}
        </div>
        <DialogFooter>
          <DialogClose asChild>
            <Button variant="outline">Cancel</Button>
          </DialogClose>
          <Button
            disabled={ticked.length === 0 || saving}
            onClick={() =>
              router.patch(
                path,
                { account_ids: ["", ...ticked] },
                {
                  preserveScroll: true,
                  onStart: () => setSaving(true),
                  onFinish: () => setSaving(false),
                  onSuccess: () => setOpen(false),
                },
              )
            }
          >
            Save
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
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
