import { defineConfig } from "astro/config";

// Static HTML. Download clicks go to Vercel Web Analytics.
export default defineConfig({
  output: "static",
  trailingSlash: "never",
});
