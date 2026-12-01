import { start } from "@rails/activestorage";
import "../controllers";

// Public pages (home, sign-in, OAuth consent) are plain ERB with Stimulus; the signed-in app is
// the Inertia entrypoint (inertia.tsx).
start();
