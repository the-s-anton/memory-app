import { Form, usePage } from "@inertiajs/react";
import { PageBody, PageHeader } from "@/components/app/page";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardFooter } from "@/components/ui/card";
import { Field, FieldDescription, FieldError, FieldLabel } from "@/components/ui/field";
import { Input } from "@/components/ui/input";
import { Spinner } from "@/components/ui/spinner";
import { Textarea } from "@/components/ui/textarea";
import { AppLayout } from "@/layouts/app-layout";
import { errorMessage } from "@/lib/utils";
import type { SharedProps } from "@/types";

interface Props extends SharedProps {
  create_path: string;
  purpose_limit: number;
}

export default function NewAccount() {
  const { props } = usePage<Props>();

  return (
    <AppLayout title="New account" breadcrumbs={[{ label: "New account" }]}>
      <PageBody className="max-w-xl">
        <PageHeader
          title="New shared account"
          description="A shared account is memory for a team or project. You can invite people once it exists."
        />
        <Card>
          <Form action={props.create_path} method="post">
            {({ errors, processing }) => {
              const error = errorMessage(errors.name);
              const purposeError = errorMessage(errors.purpose);
              return (
                <>
                  <CardContent>
                    <Field data-invalid={error ? true : undefined}>
                      <FieldLabel htmlFor="account_name">Name</FieldLabel>
                      <Input
                        id="account_name"
                        name="account[name]"
                        required
                        autoFocus
                        aria-invalid={error ? true : undefined}
                        placeholder="Acme product team"
                      />
                      {error ? (
                        <FieldError>{error}</FieldError>
                      ) : (
                        <FieldDescription>
                          People see this name when they switch accounts.
                        </FieldDescription>
                      )}
                    </Field>
                    <Field data-invalid={purposeError ? true : undefined} className="mt-6">
                      <FieldLabel htmlFor="account_purpose">What it's for</FieldLabel>
                      <Textarea
                        id="account_purpose"
                        name="account[purpose]"
                        rows={2}
                        maxLength={props.purpose_limit}
                        aria-invalid={purposeError ? true : undefined}
                        placeholder="Our roadmap, customers, decisions and who owns what"
                      />
                      {purposeError ? (
                        <FieldError>{purposeError}</FieldError>
                      ) : (
                        <FieldDescription>
                          Optional. Your team's assistants read it to decide what to save here.
                        </FieldDescription>
                      )}
                    </Field>
                  </CardContent>
                  <CardFooter className="mt-6 justify-end">
                    <Button type="submit" disabled={processing}>
                      {processing && <Spinner />}
                      Create account
                    </Button>
                  </CardFooter>
                </>
              );
            }}
          </Form>
        </Card>
      </PageBody>
    </AppLayout>
  );
}
