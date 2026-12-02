import { Form } from "@inertiajs/react";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardFooter,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Field, FieldDescription, FieldError, FieldLabel } from "@/components/ui/field";
import { Spinner } from "@/components/ui/spinner";
import { Textarea } from "@/components/ui/textarea";
import { errorMessage } from "@/lib/utils";
import type { AccountPurpose } from "@/types";

// What an account is for. Every assistant's instructions list each account with its purpose, so
// one connection can reach all of a person's accounts and still save each fact in the right one.
export function AccountPurposeCard({
  purpose,
  personal,
}: {
  purpose: AccountPurpose;
  personal: boolean;
}) {
  const description = "Your assistants read this to decide what to save here.";
  const placeholder = personal
    ? "My work, the people I know, my goals and how I like to work"
    : "The product team: our roadmap, customers, decisions and who owns what";

  if (!purpose.update_path) {
    return (
      <Card>
        <CardHeader>
          <CardTitle>What it's for</CardTitle>
          <CardDescription>
            {purpose.value || "Not set yet. Only an owner can describe this account."}
          </CardDescription>
        </CardHeader>
      </Card>
    );
  }

  return (
    <Card>
      <Form action={purpose.update_path} method="patch" options={{ preserveScroll: true }}>
        {({ errors, processing }) => {
          const error = errorMessage(errors.purpose);
          return (
            <>
              <CardHeader>
                <CardTitle>What it's for</CardTitle>
                <CardDescription>{description}</CardDescription>
              </CardHeader>
              <CardContent className="mt-6">
                <Field data-invalid={error ? true : undefined}>
                  <FieldLabel htmlFor="account_purpose" className="sr-only">
                    What it's for
                  </FieldLabel>
                  <Textarea
                    id="account_purpose"
                    name="account[purpose]"
                    defaultValue={purpose.value}
                    maxLength={purpose.limit}
                    rows={2}
                    placeholder={placeholder}
                    aria-invalid={error ? true : undefined}
                  />
                  {error ? (
                    <FieldError>{error}</FieldError>
                  ) : (
                    <FieldDescription>A sentence is enough.</FieldDescription>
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
