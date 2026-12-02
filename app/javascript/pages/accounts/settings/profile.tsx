import { usePage } from "@inertiajs/react";
import { SettingsLayout } from "@/components/app/settings-layout";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Field, FieldLabel } from "@/components/ui/field";
import { Input } from "@/components/ui/input";
import type { SettingsProps } from "@/types";

interface Props extends SettingsProps {
  email_address: string;
}

// The theme and signing out live in the account menu, so this page only shows who you are.
export default function ProfileSettings() {
  const { props } = usePage<Props>();

  return (
    <SettingsLayout title="Profile" description="You, in every account you belong to.">
      <Card>
        <CardHeader>
          <CardTitle>Your details</CardTitle>
          <CardDescription>
            You sign in with a link sent to this address. There is no password.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <Field>
            <FieldLabel htmlFor="profile_email_address">Email address</FieldLabel>
            <Input id="profile_email_address" value={props.email_address} readOnly />
          </Field>
        </CardContent>
      </Card>
    </SettingsLayout>
  );
}
