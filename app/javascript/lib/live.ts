import { router } from "@inertiajs/react";
import { createConsumer } from "@rails/actioncable";
import { useEffect } from "react";

// Every account page listens to its account's memory stream (Accounts::MemoryStreamChannel,
// which checks the person still belongs to the account). When a change commits or
// maintenance runs, the server broadcasts a refresh (Account#refresh_open_pages) and the page
// reloads its props in place, keeping scroll, open menus and anything being typed.
const consumer = createConsumer();
const RELOAD_DELAY_MS = 300;

export function useLiveRefresh(accountId: string | undefined): void {
  useEffect(() => {
    if (!accountId) return;

    let timer: ReturnType<typeof setTimeout> | undefined;
    const subscription = consumer.subscriptions.create(
      { channel: "Accounts::MemoryStreamChannel", account_id: accountId },
      {
        received() {
          clearTimeout(timer);
          timer = setTimeout(() => router.reload({ preserveErrors: true }), RELOAD_DELAY_MS);
        },
      },
    );

    return () => {
      clearTimeout(timer);
      subscription.unsubscribe();
    };
  }, [accountId]);
}
