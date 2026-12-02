import { Form, Link, router, usePage } from "@inertiajs/react";
import { Mail, Plus, Send, UserPlus } from "lucide-react";
import { Fragment, useState } from "react";
import { PageBody, PageHeader } from "@/components/app/page";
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
import { Avatar, AvatarFallback } from "@/components/ui/avatar";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Empty, EmptyDescription, EmptyHeader } from "@/components/ui/empty";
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
import { AppLayout } from "@/layouts/app-layout";
import { errorMessage } from "@/lib/utils";
import type { SharedProps } from "@/types";

interface Props extends SharedProps {
  account_name: string;
  personal: boolean;
  owner: boolean;
  members: {
    id: string;
    email_address: string;
    initials: string;
    role: string;
    remove_path: string | null;
  }[];
  invitations: {
    id: string;
    email_address: string;
    status: string;
    resend_path: string;
    withdraw_path: string;
  }[];
  create_path: string;
  new_account_path: string;
  expires_in: string;
}

export default function Members() {
  const { props } = usePage<Props>();

  return (
    <AppLayout title="Members" breadcrumbs={[{ label: "Members" }]}>
      <PageBody className="max-w-4xl">
        <PageHeader
          title="Members"
          description={
            props.personal
              ? "Personal memory is yours alone."
              : "Everyone here reads and writes the same memory, in the web app and through their own assistant."
          }
        />

        {props.personal && <SharedAccountCard newAccountPath={props.new_account_path} />}

        {props.owner && !props.personal && (
          <InviteCard createPath={props.create_path} expiresIn={props.expires_in} />
        )}

        <Card>
          <CardHeader>
            <CardTitle>People</CardTitle>
            <CardDescription>
              {props.members.length === 1 ? "1 member" : `${props.members.length} members`}
            </CardDescription>
          </CardHeader>
          <CardContent>
            <ItemGroup id="members">
              {props.members.map((member, index) => (
                <Fragment key={member.id}>
                  {index > 0 && <ItemSeparator />}
                  <Item size="sm" className="px-0">
                    <ItemMedia>
                      <Avatar className="size-8 rounded-lg">
                        <AvatarFallback className="rounded-lg text-xs">
                          {member.initials}
                        </AvatarFallback>
                      </Avatar>
                    </ItemMedia>
                    <ItemContent className="min-w-48">
                      <ItemTitle className="w-full truncate">{member.email_address}</ItemTitle>
                    </ItemContent>
                    <ItemActions className="ml-auto">
                      <Badge variant={member.role === "Owner" ? "default" : "secondary"}>
                        {member.role}
                      </Badge>
                      {member.remove_path && (
                        <RemoveButton
                          email={member.email_address}
                          path={member.remove_path}
                          accountName={props.account_name}
                        />
                      )}
                    </ItemActions>
                  </Item>
                </Fragment>
              ))}
            </ItemGroup>
          </CardContent>
        </Card>

        {props.owner && !props.personal && (
          <Card>
            <CardHeader>
              <CardTitle>Pending invitations</CardTitle>
              <CardDescription>
                Invitations expire after {props.expires_in}. Sending one again restarts that.
              </CardDescription>
            </CardHeader>
            <CardContent>
              {props.invitations.length > 0 ? (
                <ItemGroup id="invitations">
                  {props.invitations.map((invitation, index) => (
                    <Fragment key={invitation.id}>
                      {index > 0 && <ItemSeparator />}
                      <Item size="sm" className="px-0">
                        <ItemMedia variant="icon">
                          <Mail />
                        </ItemMedia>
                        {/* Wide enough that the actions wrap below on a phone. */}
                        <ItemContent className="min-w-48">
                          <ItemTitle className="w-full truncate">
                            {invitation.email_address}
                          </ItemTitle>
                          <ItemDescription>{invitation.status}</ItemDescription>
                        </ItemContent>
                        <ItemActions className="ml-auto">
                          <ResendButton path={invitation.resend_path} />
                          <WithdrawButton
                            email={invitation.email_address}
                            path={invitation.withdraw_path}
                          />
                        </ItemActions>
                      </Item>
                    </Fragment>
                  ))}
                </ItemGroup>
              ) : (
                <Empty className="border border-dashed p-6">
                  <EmptyHeader>
                    <EmptyDescription>No pending invitations.</EmptyDescription>
                  </EmptyHeader>
                </Empty>
              )}
            </CardContent>
          </Card>
        )}
      </PageBody>
    </AppLayout>
  );
}

function SharedAccountCard({ newAccountPath }: { newAccountPath: string }) {
  return (
    <Card>
      <CardHeader>
        <CardTitle>Share memory with other people</CardTitle>
        <CardDescription>
          Create a shared account for your team or project, then invite people by email. Your
          personal memory stays private.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <Button asChild>
          <Link href={newAccountPath}>
            <Plus />
            Create a shared account
          </Link>
        </Button>
      </CardContent>
    </Card>
  );
}

function InviteCard({ createPath, expiresIn }: { createPath: string; expiresIn: string }) {
  return (
    <Card>
      <CardHeader>
        <CardTitle>Invite someone</CardTitle>
        <CardDescription>
          They get an email with a link that signs them in and adds them here.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <Form action={createPath} method="post" resetOnSuccess options={{ preserveScroll: true }}>
          {({ errors, processing }) => {
            const error = errorMessage(errors.email_address);
            return (
              <Field data-invalid={error ? true : undefined}>
                <FieldLabel htmlFor="invitation_email_address">Email address</FieldLabel>
                <div className="flex flex-col gap-2 sm:flex-row">
                  <Input
                    id="invitation_email_address"
                    name="account_invitation[email_address]"
                    type="email"
                    autoComplete="off"
                    required
                    placeholder="name@company.com"
                    aria-invalid={error ? true : undefined}
                    className="sm:flex-1"
                  />
                  <Button type="submit" disabled={processing}>
                    {processing ? <Spinner /> : <UserPlus />}
                    Send invitation
                  </Button>
                </div>
                {error ? (
                  <FieldError>{error}</FieldError>
                ) : (
                  <FieldDescription>
                    The link works once and expires after {expiresIn}.
                  </FieldDescription>
                )}
              </Field>
            );
          }}
        </Form>
      </CardContent>
    </Card>
  );
}

function ResendButton({ path }: { path: string }) {
  const [sending, setSending] = useState(false);

  return (
    <Button
      variant="ghost"
      size="sm"
      disabled={sending}
      onClick={() =>
        router.post(
          path,
          {},
          {
            preserveScroll: true,
            onStart: () => setSending(true),
            onFinish: () => setSending(false),
          },
        )
      }
    >
      {sending ? <Spinner /> : <Send />}
      Resend
    </Button>
  );
}

function RemoveButton({
  email,
  path,
  accountName,
}: {
  email: string;
  path: string;
  accountName: string;
}) {
  return (
    <AlertDialog>
      <AlertDialogTrigger asChild>
        <Button variant="ghost" size="sm">
          Remove
        </Button>
      </AlertDialogTrigger>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Remove {email}?</AlertDialogTitle>
          <AlertDialogDescription>
            They lose access to {accountName} right away, in the web app and through their
            assistant. Memories they wrote stay. You can invite them again later.
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Keep them</AlertDialogCancel>
          <AlertDialogAction
            variant="destructive"
            onClick={() => router.delete(path, { preserveScroll: true })}
          >
            Remove
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}

function WithdrawButton({ email, path }: { email: string; path: string }) {
  return (
    <AlertDialog>
      <AlertDialogTrigger asChild>
        <Button variant="ghost" size="sm">
          Withdraw
        </Button>
      </AlertDialogTrigger>
      <AlertDialogContent>
        <AlertDialogHeader>
          <AlertDialogTitle>Withdraw the invitation?</AlertDialogTitle>
          <AlertDialogDescription>
            The link sent to {email} stops working. You can invite them again later.
          </AlertDialogDescription>
        </AlertDialogHeader>
        <AlertDialogFooter>
          <AlertDialogCancel>Keep it</AlertDialogCancel>
          <AlertDialogAction
            variant="destructive"
            onClick={() => router.delete(path, { preserveScroll: true })}
          >
            Withdraw
          </AlertDialogAction>
        </AlertDialogFooter>
      </AlertDialogContent>
    </AlertDialog>
  );
}
