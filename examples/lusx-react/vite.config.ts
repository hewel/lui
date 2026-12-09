import react from "@vitejs/plugin-react";
import lusx from "lusx-ts/vite";
import { defineConfig } from "vite";

export default defineConfig({
  plugins: [
    lusx({
      darkMode: { selector: '[data-theme="dark"]' },
    }),
    react(),
  ],
});
