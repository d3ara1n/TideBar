import sitemap from "@astrojs/sitemap";
import { defineConfig } from "astro/config";

export default defineConfig({
  site: "https://tidebar.dearain.dev",
  integrations: [sitemap()],
  output: "static",
  compressHTML: true,
  trailingSlash: "always"
});
