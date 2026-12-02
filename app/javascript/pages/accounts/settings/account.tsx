import { Form, Link, router, usePage } from "@inertiajs/react";
import { LogOut, Plus, Trash2 } from "lucide-react";
import { useState } from "react";
import { AccountPurposeCard } from "@/components/app/account-purpose";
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
import {
  Card,
  CardAction,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Field, FieldDescription, FieldError, FieldLabel } from "@/components/ui/field";
import { Input } from "@/components/ui/input";
import {
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemGroup,
  ItemSeparator,
  ItemTitle,
} from "@/components/ui/item";
import { Spinner } from "@/components/ui/spinner";
import { errorMessage } from "@/lib/utils";
import type { AccountPurpose, SettingsProps } from "@/types";

interface Props extends SettingsProps {
  name: string;
  personal: boolean;
  purpose: AccountPurpose;
  update_path: string | null;
  leave_path: string | null;
  delete_path: string | null;
  new_account_path: string;
}

export default function AccountSettings() {
  const { props } = usePage<Props>();

  return (
    <SettingsLayout
      title="Account"
      description={
        props.personal
          ? "Your personal memory. Only you and your assistants can read it."
          : "Shared memory for everyone who belongs to this account."
      }
    >
      {props.update_path ? (
        <NameForm name={props.name} path={props.update_path} />
      ) : (
        <Card>
          <CardHeader>
            <CardTitle>Name</CardTitle>
            <CardDescription>
              {props.personal
                ? "Your personal account keeps its name."
                : "Only an owner can rename this account."}
            </CardDescription>
          </CardHeader>
          <CardContent>
            <Input aria-label="Account name" value={props.name} readOnly />
          </CardContent>
        </Card>
      )}

      <AccountPurposeCard purpose={props.purpose} personal={props.personal} />

      <Card>
        <CardHeader>
          <CardTitle>Shared accounts</CardTitle>
          <CardDescription className="col-start-1">
            Shared memory for a team or project. Create one, then invite people by email.
          </CardDescription>
          <CardAction className="col-start-1 row-start-3 mt-2 justify-self-start sm:col-start-2 sm:row-span-2 sm:row-start-1 sm:mt-0 sm:justify-self-end">
            <Button variant="outline" asChild>
              <Link href={props.new_account_path}>
                <Plus />
                New shared account
              </Link>
            </Button>
          </CardAction>
        </CardHeader>
      </Card>

      {(props.leave_path || props.delete_path) && (
        <DangerZone name={props.name} leavePath={props.leave_path} deletePath={props.delete_path} />
      )}
    </SettingsLayout>
  );
}

function NameForm({ name, path }: { name: string; path: string }) {
  return (
    <Card>
      <Form action={path} method="patch" options={{ preserveScroll: true }}>
        {({ errors, processing }) => {
          const error = errorMessage(errors.name);
          return (
            <>
              <CardHeader>
                <CardTitle>Name</CardTitle>
                <CardDescription>People see it when they switch accounts.</CardDescription>
              </CardHeader>
              <CardContent className="mt-6">
                <Field data-invalid={error ? true : undefined}>
                  <FieldLabel htmlFor="account_name" className="sr-only">
                    Name
                  </FieldLabel>
                  <Input
                    id="account_name"
                    name="account[name]"
                    defaultValue={name}
                    required
                    aria-invalid={error ? true : undefined}
                  />
                  {error ? (
                    <FieldError>{error}</FieldError>
                  ) : (
                    <FieldDescription>Members see the new name right away.</FieldDescription>
                  )}
                </Field>
              </CardContent>
              <CardFooter className="mt-6 justify-end">
                <Button type="submit" disabled={processing}>
                  {processing && <Spinner />}
                  Save
                </Button>
              </CardFooter>
            </>
          );
        }}
      </Form>
    </Card>
  );
}

function DangerZone({
  name,
  leavePath,
  deletePath,
}: {
  name: string;
  leavePath: string | null;
  deletePath: string | null;
}) {
  return (
    <Card className="border-destructive/40">
      <CardHeader>
        <CardTitle>Danger zone</CardTitle>
        <CardDescription>Leaving or deleting takes effect right away.</CardDescription>
      </CardHeader>
      <CardContent>
        <ItemGroup>
          {leavePath && <LeaveRow name={name} path={leavePath} />}
          {leavePath && deletePath && <ItemSeparator />}
          {deletePath && <DeleteRow name={name} path={deletePath} />}
        </ItemGroup>
      </CardContent>
    </Card>
  );
}

function LeaveRow({ name, path }: { name: string; path: string }) {
  return (
    <Item size="sm" className="px-0">
      <ItemContent className="min-w-48">
        <ItemTitle>Leave {name}</ItemTitle>
        <ItemDescription>
          You lose access in the web app and through your assistants. Memories you wrote stay.
        </ItemDescription>
      </ItemContent>
      <ItemActions className="ml-auto">
        <AlertDialog>
          <AlertDialogTrigger asChild>
            <Button variant="outline">
              <LogOut />
              Leave
            </Button>
          </AlertDialogTrigger>
          <AlertDialogContent>
            <AlertDialogHeader>
              <AlertDialogTitle>Leave {name}?</AlertDialogTitle>
              <AlertDialogDescription>
                You stop seeing its memory right away. An owner can invite you back.
              </AlertDialogDescription>
            </AlertDialogHeader>
            <AlertDialogFooter>
              <AlertDialogCancel>Stay</AlertDialogCancel>
              <AlertDialogAction variant="destructive" onClick={() => router.post(path)}>
                Leave
              </AlertDialogAction>
            </AlertDialogFooter>
          </AlertDialogContent>
        </AlertDialog>
      </ItemActions>
    </Item>
  );
}

function DeleteRow({ name, path }: { name: string; path: string }) {
  const [typed, setTyped] = useState("");

  return (
    <Item size="sm" className="px-0">
      <ItemContent className="min-w-48">
        <ItemTitle>Delete {name}</ItemTitle>
        <ItemDescription>
          Deletes its memory for everyone and disconnects their assistants from it.
        </ItemDescription>
      </ItemContent>
      <ItemActions className="ml-auto">
        <AlertDialog onOpenChange={() => setTyped("")}>
          <AlertDialogTrigger asChild>
            <Button variant="destructive">
              <Trash2 />
              Delete
            </Button>
          </AlertDialogTrigger>
          <AlertDialogContent>
            <Form action={path} method="post">
              {({ errors, processing }) => {
                const error = errorMessage(errors.confirmation);
                return (
                  <div className="flex flex-col gap-4">
                    <AlertDialogHeader>
                      <AlertDialogTitle>Delete {name}?</AlertDialogTitle>
                      <AlertDialogDescription>
                        Every page, its history and every member's access go away. This can't be
                        undone.
                      </AlertDialogDescription>
                    </AlertDialogHeader>
                    <Field data-invalid={error ? true : undefined}>
                      <FieldLabel htmlFor="deletion_confirmation">
                        Type {name} to confirm
                      </FieldLabel>
                      <Input
                        id="deletion_confirmation"
                        name="confirmation"
                        autoComplete="off"
                        value={typed}
                        onChange={(event) => setTyped(event.target.value)}
                        aria-invalid={error ? true : undefined}
                      />
                      {error && <FieldError>{error}</FieldError>}
                    </Field>
                    <AlertDialogFooter>
                      <AlertDialogCancel type="button">Keep it</AlertDialogCancel>
                      <Button
                        type="submit"
                        variant="destructive"
                        disabled={typed !== name || processing}
                      >
                        {processing && <Spinner />}
                        Delete account
                      </Button>
                    </AlertDialogFooter>
                  </div>
                );
              }}
            </Form>
          </AlertDialogContent>
        </AlertDialog>
      </ItemActions>
    </Item>
  );
}
