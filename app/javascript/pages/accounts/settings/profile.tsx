import { usePage } from "@inertiajs/react";
import { LogOut } from "lucide-react";
import { SettingsLayout } from "@/components/app/settings-layout";
import { SignOutForm } from "@/components/app/sign-out-form";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import {
  Field,
  FieldContent,
  FieldDescription,
  FieldGroup,
  FieldLabel,
  FieldSeparator,
} from "@/components/ui/field";
import { Input } from "@/components/ui/input";
import { ToggleGroup, ToggleGroupItem } from "@/components/ui/toggle-group";
import { THEMES, useTheme } from "@/lib/theme";
import type { SettingsProps, Theme } from "@/types";

interface Props extends SettingsProps {
  email_address: string;
}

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
          <FieldGroup>
            <Field>
              <FieldLabel htmlFor="profile_email_address">Email address</FieldLabel>
              <Input id="profile_email_address" value={props.email_address} readOnly />
            </Field>
            <FieldSeparator />
            <ThemeField />
          </FieldGroup>
        </CardContent>
      </Card>
      <Card>
        <CardHeader>
          <CardTitle>Sign out</CardTitle>
          <CardDescription>
            Sign out of this browser. Your assistants stay connected.
          </CardDescription>
        </CardHeader>
        <CardContent>
          <SignOutForm action={props.shell.sign_out_path}>
            <Button type="submit" variant="outline">
              <LogOut />
              Sign out
            </Button>
          </SignOutForm>
        </CardContent>
      </Card>
    </SettingsLayout>
  );
}

// The theme lives in the shell's provider, so this reads it from inside the layout.
function ThemeField() {
  const { theme, setTheme } = useTheme();

  return (
    <Field orientation="responsive">
      <FieldContent>
        <FieldLabel id="profile_theme">Theme</FieldLabel>
        <FieldDescription>System follows your device.</FieldDescription>
      </FieldContent>
      <ToggleGroup
        type="single"
        variant="outline"
        aria-labelledby="profile_theme"
        value={theme}
        onValueChange={(value) => value && setTheme(value as Theme)}
      >
        {THEMES.map(({ value, label, icon: Icon }) => (
          <ToggleGroupItem key={value} value={value} aria-label={label} className="px-3">
            <Icon />
            {label}
          </ToggleGroupItem>
        ))}
      </ToggleGroup>
    </Field>
  );
}
