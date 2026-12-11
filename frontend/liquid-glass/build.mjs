import { execFileSync } from "node:child_process"
import { fileURLToPath } from "node:url"
import { build } from "esbuild"

const directory = fileURLToPath(new URL("./", import.meta.url))

await build({
  absWorkingDir: directory,
  entryPoints: ["index.jsx"],
  outfile: "../../app/assets/javascripts/notae-liquid-glass.js",
  bundle: true,
  minify: true,
  format: "esm",
  jsx: "automatic",
  target: "es2022",
  legalComments: "eof",
  define: { "process.env.NODE_ENV": '"production"' }
})

execFileSync(process.execPath, [
  "node_modules/@tailwindcss/cli/dist/index.mjs",
  "--input", "utilities.css",
  "--output", "../../app/assets/stylesheets/notae-liquid-glass.css",
  "--minify"
], { cwd: directory, stdio: "inherit" })
