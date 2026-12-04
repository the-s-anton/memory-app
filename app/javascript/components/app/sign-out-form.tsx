import { router } from "@inertiajs/react";
import type { ReactNode } from "react";

// Signing out leaves the Inertia app for the sign-in page, so it is a plain form post with the
// page's CSRF token, not an Inertia visit. It first clears the key that decrypts this tab's
// history (config.encrypt_history), so Back can't show the pages that were open.
export function SignOutForm({ action, children }: { action: string; children: ReactNode }) {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? "";

  return (
    <form method="post" action={action} onSubmit={() => router.clearHistory()}>
      <input type="hidden" name="_method" value="delete" />
      <input type="hidden" name="authenticity_token" value={token} />
      {children}
    </form>
  );
}
