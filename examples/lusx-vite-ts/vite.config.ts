import { defineConfig } from "vite";
import { lusx } from "lusx-ts/vite";

export default defineConfig({
  plugins: [lusx()],
});
