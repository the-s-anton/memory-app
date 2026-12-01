import { createInertiaApp, type ResolvedComponent } from "@inertiajs/react";
import { createRoot } from "react-dom/client";

// The signed-in app: Rails controllers render React pages from app/javascript/pages.
const pages = import.meta.glob<{ default: ResolvedComponent }>("../pages/**/*.tsx");

createInertiaApp({
  resolve: async (name) => {
    const page = pages[`../pages/${name}.tsx`];
    if (!page) throw new Error(`No page component for ${name}`);
    return (await page()).default;
  },
  setup({ el, App, props }) {
    if (el) createRoot(el).render(<App {...props} />);
  },
  progress: { color: "var(--primary)", showSpinner: false },
});
