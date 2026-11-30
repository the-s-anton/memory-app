import type { Controller } from "@hotwired/stimulus";
import { application } from "./application";

const controllers = import.meta.glob<{ default: typeof Controller }>("./**/*_controller.ts", {
  eager: true,
});

for (const [path, module] of Object.entries(controllers)) {
  const identifier = path
    .replace(/^\.\//, "")
    .replace(/_controller\.ts$/, "")
    .replaceAll("_", "-")
    .replaceAll("/", "--");
  application.register(identifier, module.default);
}
