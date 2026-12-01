import { Turbo } from "@hotwired/turbo-rails";
import { start } from "@rails/activestorage";
import "../controllers";
import "../live_updates";

// Links and forms behave as plain HTML: full page loads and normal form posts. Turbo stays only
// for live updates, which refresh an open page in place over Action Cable (see live_updates.ts).
Turbo.config.drive.enabled = false;
Turbo.config.forms.mode = "off";

start();
