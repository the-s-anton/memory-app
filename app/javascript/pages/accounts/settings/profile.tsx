import { Form, router, usePage } from "@inertiajs/react";
import { Clock, Mail, MoreHorizontal, Plus } from "lucide-react";
import { Fragment, useState } from "react";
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
} from "@/components/ui/alert-dialog";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
} from "@/components/ui/dropdown-menu";
import { Field, FieldDescription, FieldError, FieldLabel } from "@/components/ui/field";
import { Input } from "@/components/ui/input";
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
import { Spinner } from "@/components/ui/spinner";
import { errorMessage } from "@/lib/utils";
import type { SettingsProps } from "@/types";

interface EmailAddress {
  id: string;
  email_address: string;
  primary: boolean;
  make_primary_path: string | null;
  remove_path: string | null;
}

interface Props extends SettingsProps {
  email_addresses: EmailAddress[];
  pending_email_addresses: string[];
  create_email_address_path: string;
  expires_in: string;
}

// The theme and signing out live in the account menu, so this page only shows who you are: the
// addresses you sign in with, in every account you belong to.
export default function ProfileSettings() {
  const { props } = usePage<Props>();

  return (
    <SettingsLayout title="Profile" description="You, in every account you belong to.">
      <Card>
        <CardHeader>
          <CardTitle>Email addresses</CardTitle>
          <CardDescription>
            Sign in with any of them, using a link we email you. Invitations sent to any of them
            reach you here. Our emails go to your primary address.
          </CardDescription>
        </CardHeader>
        <CardContent className="flex flex-col gap-6">
          <ItemGroup id="email_addresses">
            {props.email_addresses.map((address, index) => (
              <Fragment key={address.id}>
                {index > 0 && <ItemSeparator />}
                <EmailAddressItem address={address} />
              </Fragment>
            ))}
            {props.pending_email_addresses.map((address) => (
              <Fragment key={address}>
                <ItemSeparator />
                <Item size="sm" className="px-0">
                  <ItemMedia variant="icon">
                    <Clock />
                  </ItemMedia>
                  <ItemContent className="min-w-0">
                    <ItemTitle className="w-full truncate">{address}</ItemTitle>
                    <ItemDescription>
                      Waiting for you to open the link we sent there.
                    </ItemDescription>
                  </ItemContent>
                </Item>
              </Fragment>
            ))}
          </ItemGroup>
          <AddEmailAddressForm
            path={props.create_email_address_path}
            expiresIn={props.expires_in}
          />
        </CardContent>
      </Card>
    </SettingsLayout>
  );
}

function EmailAddressItem({ address }: { address: EmailAddress }) {
  const [removing, setRemoving] = useState(false);
  const { make_primary_path: makePrimaryPath, remove_path: removePath } = address;

  return (
    <Item size="sm" className="px-0">
      <ItemMedia variant="icon">
        <Mail />
      </ItemMedia>
      <ItemContent className="min-w-0">
        <ItemTitle className="w-full">
          <span className="truncate">{address.email_address}</span>
          {address.primary && <Badge variant="secondary">Primary</Badge>}
        </ItemTitle>
      </ItemContent>
      {makePrimaryPath && removePath && (
        <ItemActions className="ml-auto">
          <DropdownMenu>
            <DropdownMenuTrigger asChild>
              <Button
                variant="ghost"
                size="icon-sm"
                aria-label={`Options for ${address.email_address}`}
              >
                <MoreHorizontal />
              </Button>
            </DropdownMenuTrigger>
            <DropdownMenuContent align="end">
              <DropdownMenuItem
                onSelect={() => router.post(makePrimaryPath, {}, { preserveScroll: true })}
              >
                Make primary
              </DropdownMenuItem>
              <DropdownMenuItem variant="destructive" onSelect={() => setRemoving(true)}>
                Remove
              </DropdownMenuItem>
            </DropdownMenuContent>
          </DropdownMenu>
          <AlertDialog open={removing} onOpenChange={setRemoving}>
            <AlertDialogContent>
              <AlertDialogHeader>
                <AlertDialogTitle>Remove {address.email_address}?</AlertDialogTitle>
                <AlertDialogDescription>
                  You won't be able to sign in with it, and new invitations sent to it won't reach
                  you. You can add it again later.
                </AlertDialogDescription>
              </AlertDialogHeader>
              <AlertDialogFooter>
                <AlertDialogCancel>Keep it</AlertDialogCancel>
                <AlertDialogAction
                  variant="destructive"
                  onClick={() => router.delete(removePath, { preserveScroll: true })}
                >
                  Remove
                </AlertDialogAction>
              </AlertDialogFooter>
            </AlertDialogContent>
          </AlertDialog>
        </ItemActions>
      )}
    </Item>
  );
}

function AddEmailAddressForm({ path, expiresIn }: { path: string; expiresIn: string }) {
  return (
    <Form action={path} method="post" resetOnSuccess options={{ preserveScroll: true }}>
      {({ errors, processing }) => {
        const error = errorMessage(errors.email_address);
        return (
          <Field data-invalid={error ? true : undefined}>
            <FieldLabel htmlFor="email_address_email_address">Add an email address</FieldLabel>
            <div className="flex flex-col gap-2 sm:flex-row">
              <Input
                id="email_address_email_address"
                name="email_address[email_address]"
                type="email"
                autoComplete="email"
                required
                placeholder="Work or other email address"
                aria-invalid={error ? true : undefined}
                className="sm:flex-1"
              />
              <Button type="submit" variant="outline" disabled={processing}>
                {processing ? <Spinner /> : <Plus />}
                Add address
              </Button>
            </div>
            {error ? (
              <FieldError>{error}</FieldError>
            ) : (
              <FieldDescription>
                We'll email it a link to confirm. Open it in this browser within {expiresIn}. If the
                address already has its own login, you can merge the two.
              </FieldDescription>
            )}
          </Field>
        );
      }}
    </Form>
  );
}
