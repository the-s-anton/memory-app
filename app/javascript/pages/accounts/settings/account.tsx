import { Form, Link, router, usePage } from "@inertiajs/react";
import { LogOut, Plus } from "lucide-react";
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
import { Spinner } from "@/components/ui/spinner";
import { errorMessage } from "@/lib/utils";
import type { SettingsProps } from "@/types";

interface Props extends SettingsProps {
  name: string;
  personal: boolean;
  update_path: string | null;
  leave_path: string | null;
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

      <Card>
        <CardHeader>
          <CardTitle>Shared accounts</CardTitle>
          <CardDescription className="col-start-1">
            Memory for a team or project. Create one, then invite people by email.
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

      {props.leave_path && <DangerZone name={props.name} leavePath={props.leave_path} />}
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

function DangerZone({ name, leavePath }: { name: string; leavePath: string }) {
  return (
    <Card className="border-destructive/40">
      <CardHeader>
        <CardTitle>Leave {name}</CardTitle>
        <CardDescription className="col-start-1">
          You lose access in the web app and through your assistants. Memories you wrote stay.
        </CardDescription>
        <CardAction className="col-start-1 row-start-3 mt-2 justify-self-start sm:col-start-2 sm:row-span-2 sm:row-start-1 sm:mt-0 sm:justify-self-end">
          <AlertDialog>
            <AlertDialogTrigger asChild>
              <Button variant="destructive">
                <LogOut />
                Leave account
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
                <AlertDialogAction variant="destructive" onClick={() => router.post(leavePath)}>
                  Leave
                </AlertDialogAction>
              </AlertDialogFooter>
            </AlertDialogContent>
          </AlertDialog>
        </CardAction>
      </CardHeader>
    </Card>
  );
}
