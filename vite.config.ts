import { fileURLToPath } from "node:url";
import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";
import RubyPlugin from "vite-plugin-ruby";

export default defineConfig({
  plugins: [RubyPlugin(), react(), tailwindcss()],
  resolve: { alias: { "@": fileURLToPath(new URL("./app/javascript", import.meta.url)) } },
  build: { sourcemap: false },
});
