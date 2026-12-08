import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import fsp from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { describe, test } from "node:test";
import { pathToFileURL } from "node:url";

const pkgRoot = path.resolve(import.meta.dirname, "..");
const repoRoot = path.resolve(pkgRoot, "..", "..");
const exampleSrcDir = path.join(repoRoot, "examples", "lusx-vite-ts");

const BLUE_500_OKLCH = "oklch(62.3% 0.214 259.815)";
const EMERALD_500_OKLCH = "oklch(69.6% 0.17 162.48)";
const SLATE_900_OKLCH = "oklch(20.8% 0.042 265.755)";
const AMBER_500_OKLCH = "oklch(76.9% 0.188 70.08)";
// Production Vite builds run Lightning CSS (stripping leading zero in decimals).
const BLUE_500_BUILT = "oklch(62.3% .214 259.815)";
const EMERALD_500_BUILT = "oklch(69.6% .17 162.48)";
const SLATE_900_BUILT = "oklch(20.8% .042 265.755)";
const AMBER_500_BUILT = "oklch(76.9% .188 70.08)";

async function listFilesRecursive(dir) {
  const out = [];
  for (const entry of await fsp.readdir(dir, { withFileTypes: true })) {
    const abs = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      out.push(...(await listFilesRecursive(abs)));
    } else {
      out.push(abs);
    }
  }
  return out;
}

function extractStylesheetHref(html) {
  const match = html.match(
    /<link\b[^>]*\brel=["']stylesheet["'][^>]*\bhref=["']([^"']+)["'][^>]*>/i,
  );
  assert.ok(match, `Expected <link rel="stylesheet"> in HTML:\n${html}`);
  return match[1];
}

function extractModuleScriptSrc(html) {
  const match = html.match(/<script\b[^>]*\btype=["']module["'][^>]*\bsrc=["']([^"']+)["'][^>]*>/i);
  assert.ok(match, `Expected <script type="module" src="..."> in HTML:\n${html}`);
  return match[1];
}

function resolveHtmlAsset(outDir, assetUrl) {
  const rel = assetUrl.replace(/^\/+/, "").replace(/^\.\//, "");
  return path.join(outDir, rel);
}

function resolvePnpmStoreDir() {
  const stdout = execFileSync("pnpm", ["store", "path"], {
    cwd: repoRoot,
    encoding: "utf8",
    stdio: ["ignore", "pipe", "pipe"],
  });
  const lines = stdout
    .split(/\r?\n/)
    .map((line) => line.trim())
    .filter(Boolean);
  const storeDir = lines.at(-1);
  assert.ok(storeDir && fs.existsSync(storeDir), `Expected valid pnpm store path, got: ${stdout}`);
  return storeDir;
}

async function collectTransitiveDevGraph(server, entryUrls) {
  const client = server.environments.client;
  const visited = new Set();
  const queue = [...entryUrls];
  const ids = new Set();

  while (queue.length > 0) {
    const url = queue.shift();
    if (!url || visited.has(url)) continue;
    visited.add(url);
    const result = await client.transformRequest(url);
    assert.ok(result, `Expected Vite dev transformRequest result for ${url}`);
    const mod =
      (await client.moduleGraph.getModuleByUrl(url)) ?? client.moduleGraph.getModuleById(url);
    if (!mod) continue;
    if (mod.id) ids.add(mod.id);
    for (const dep of mod.importedModules) {
      if (dep.id) ids.add(dep.id);
      if (dep.url && !visited.has(dep.url) && !dep.url.startsWith("/@vite/")) {
        queue.push(dep.url);
      }
    }
  }
  return [...ids];
}

describe("lusx-ts packed tarball consumer acceptance", () => {
  test("packs cleanly without build/dev/javascript and builds/runs examples/lusx-vite-ts in isolation", async () => {
    const tmpRoot = await fsp.mkdtemp(path.join(os.tmpdir(), "lusx-tarball-"));
    try {
      const packDir = path.join(tmpRoot, "pack");
      const appDir = path.join(tmpRoot, "app");
      await fsp.mkdir(packDir, { recursive: true });
      await fsp.mkdir(appDir, { recursive: true });

      // 1. Pack packages/lusx into an isolated tarball.
      execFileSync("pnpm", ["pack", "--pack-destination", packDir], {
        cwd: pkgRoot,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "pipe"],
      });

      const tarballs = (await fsp.readdir(packDir)).filter((f) => f.endsWith(".tgz"));
      assert.equal(tarballs.length, 1, `Expected 1 .tgz tarball, found ${tarballs.join(", ")}`);
      const tgzPath = path.join(packDir, tarballs[0]);

      // 2. Assert tarball contains required dist files and ZERO build/dev/javascript or .gleam files.
      const tarListing = execFileSync("tar", ["-tzf", tgzPath], {
        encoding: "utf8",
      })
        .split("\n")
        .map((line) => line.trim())
        .filter(Boolean);

      for (const entry of tarListing) {
        assert.equal(
          entry.includes("build/dev/javascript"),
          false,
          `Tarball must not contain build/dev/javascript: ${entry}`,
        );
        assert.equal(
          entry.startsWith("package/build/"),
          false,
          `Tarball must not contain package/build/: ${entry}`,
        );
        assert.equal(
          entry.endsWith(".gleam"),
          false,
          `Tarball must not contain .gleam source: ${entry}`,
        );
      }

      for (const expected of [
        "package/package.json",
        "package/dist/index.js",
        "package/dist/index.d.ts",
        "package/dist/s.js",
        "package/dist/c.js",
        "package/dist/var.js",
        "package/dist/runtime.js",
        "package/dist/vite.js",
        "package/dist/vite.d.ts",
        "package/dist/rolldown.js",
        "package/dist/_compiler.js",
        "package/dist/_uncompiled.js",
      ]) {
        assert.ok(tarListing.includes(expected), `Expected ${expected} inside packed tarball`);
      }

      // 3. Copy examples/lusx-vite-ts into isolated temp dir and run a real isolated install against the .tgz.
      await fsp.cp(exampleSrcDir, appDir, {
        recursive: true,
        filter: (src) => {
          const base = path.basename(src);
          return base !== "node_modules" && base !== "dist";
        },
      });

      const appPkgPath = path.join(appDir, "package.json");
      const appPkg = JSON.parse(await fsp.readFile(appPkgPath, "utf8"));
      const installedVitePkg = JSON.parse(
        await fsp.readFile(path.join(pkgRoot, "node_modules/vite/package.json"), "utf8"),
      );
      appPkg.dependencies = { ...appPkg.dependencies, "lusx-ts": `file:${tgzPath}` };
      appPkg.devDependencies = { ...appPkg.devDependencies, vite: installedVitePkg.version };
      await fsp.writeFile(appPkgPath, `${JSON.stringify(appPkg, null, 2)}\n`);

      const storeDir = resolvePnpmStoreDir();
      execFileSync(
        "pnpm",
        [
          "install",
          "--offline",
          "--ignore-scripts",
          "--no-frozen-lockfile",
          "--store-dir",
          storeDir,
        ],
        {
          cwd: appDir,
          encoding: "utf8",
          stdio: ["ignore", "pipe", "pipe"],
        },
      );

      const appNodeModules = path.join(appDir, "node_modules");
      const installedLusxDir = await fsp.realpath(path.join(appNodeModules, "lusx-ts"));
      const installedViteDir = await fsp.realpath(path.join(appNodeModules, "vite"));
      const realAppDir = await fsp.realpath(appDir);
      const realRepoRoot = await fsp.realpath(repoRoot);
      assert.ok(
        installedLusxDir.startsWith(`${realAppDir}${path.sep}`),
        `Installed lusx must live inside isolated appDir, got ${installedLusxDir}`,
      );
      assert.ok(
        installedViteDir.startsWith(`${realAppDir}${path.sep}`),
        `Installed vite must live inside isolated appDir, got ${installedViteDir}`,
      );
      assert.equal(
        installedLusxDir.startsWith(`${realRepoRoot}${path.sep}`),
        false,
        `Installed lusx must not link into producer checkout: ${installedLusxDir}`,
      );

      // Verify zero "build/dev/javascript" references inside installed dist/.
      const extractedDistFiles = await listFilesRecursive(path.join(installedLusxDir, "dist"));
      for (const file of extractedDistFiles) {
        const text = await fsp.readFile(file, "utf8");
        assert.equal(
          text.includes("build/dev/javascript"),
          false,
          `Installed dist file leaks build/dev/javascript: ${path.relative(installedLusxDir, file)}`,
        );
      }

      // 4. Invoke the consumer's installed TypeScript tool (`pnpm run typecheck`) against packed .d.ts files.
      execFileSync("pnpm", ["run", "typecheck"], {
        cwd: appDir,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "pipe"],
      });

      const viteEntry = path.join(installedViteDir, "dist", "node", "index.js");
      const vite = await import(pathToFileURL(viteEntry).href);
      const viteConfigFile = path.join(appDir, "vite.config.ts");
      const viteBin = path.join(appNodeModules, ".bin", "vite");
      assert.ok(fs.existsSync(viteBin), `Expected installed consumer vite binary at ${viteBin}`);

      const tokensPath = path.join(appDir, "src", "tokens.ts");
      const originalTokens = await fsp.readFile(tokensPath, "utf8");
      assert.ok(originalTokens.includes("c.blue500"));

      // 5. Verify Vite 8 dev mode serves virtual:lusx.css, prunes lusx/s, and tracks lazy + token edits.
      const server = await vite.createServer({
        root: appDir,
        configFile: viteConfigFile,
        logLevel: "silent",
        server: { middlewareMode: true, ws: false },
      });
      try {
        const mainTransformed = await server.transformRequest("/src/main.ts");
        assert.ok(mainTransformed?.code, "Expected transformed /src/main.ts in Vite dev");
        assert.equal(
          mainTransformed.code.includes("lusx-ts/s"),
          false,
          "Vite dev transform must prune eliminated lusx-ts/s import",
        );

        const devCssInitial = await server.transformRequest("virtual:lusx.css");
        assert.ok(devCssInitial?.code, "Expected virtual:lusx.css in Vite dev");
        assert.ok(
          devCssInitial.code.includes(BLUE_500_OKLCH),
          "Expected blue500 rule in initial dev virtual:lusx.css",
        );
        assert.ok(
          devCssInitial.code.includes("var(--accent)"),
          "Expected var(--accent) rule in initial dev virtual:lusx.css",
        );

        // Transforming lazy module adds its styles to virtual:lusx.css.
        const lazyTransformed = await server.transformRequest("/src/LazyPanel.ts");
        assert.ok(lazyTransformed?.code, "Expected transformed /src/LazyPanel.ts");
        assert.equal(lazyTransformed.code.includes("lusx-ts/s"), false);

        const devCssWithLazy = await server.transformRequest("virtual:lusx.css");
        assert.ok(
          devCssWithLazy?.code.includes(SLATE_900_OKLCH) &&
            devCssWithLazy?.code.includes(AMBER_500_OKLCH),
          "Expected LazyPanel rules in dev virtual:lusx.css after lazy transform",
        );

        // Verify the full transitive Vite dev ESM graph loads runtime/var/c only and ZERO fallback/declaration/Gleam chunks.
        const devGraphIds = await collectTransitiveDevGraph(server, [
          "/src/main.ts",
          "/src/LazyPanel.ts",
          "/src/tokens.ts",
        ]);
        const normalizedGraphIds = devGraphIds.map((id) =>
          id.split(/[?#]/, 1)[0].replaceAll("\\", "/"),
        );
        assert.ok(
          normalizedGraphIds.some((id) => id.endsWith("/dist/runtime.js")),
          `Expected dist/runtime.js in transitive dev graph:\n${normalizedGraphIds.join("\n")}`,
        );
        assert.ok(
          normalizedGraphIds.some((id) => id.endsWith("/dist/var.js")),
          `Expected dist/var.js in transitive dev graph (redirected from tokens.ts):\n${normalizedGraphIds.join("\n")}`,
        );
        for (const forbidden of [
          /\/dist\/index\.js\b/,
          /\/dist\/_uncompiled\.js\b/,
          /\/dist\/s\.js\b/,
          /\/dist\/chunks\/s-/,
          /\/dist\/_compiler\.js\b/,
          /gleam/i,
        ]) {
          assert.equal(
            normalizedGraphIds.some((id) => forbidden.test(id)),
            false,
            `Transitive Vite dev graph leaked ${forbidden}:\n${normalizedGraphIds.join("\n")}`,
          );
        }

        // Editing src/tokens.ts triggers hotUpdate invalidation of dependent main.ts + virtual:lusx.css.
        const clientEnv = server.environments.client;
        const origSend = clientEnv.hot.send.bind(clientEnv.hot);
        const hmrUpdateReceived = new Promise((resolve, reject) => {
          const timer = setTimeout(
            () => reject(new Error("Timed out waiting for Vite HMR update on tokens.ts edit")),
            5000,
          );
          clientEnv.hot.send = (payload) => {
            origSend(payload);
            if (payload && (payload.type === "update" || payload.type === "full-reload")) {
              clearTimeout(timer);
              clientEnv.hot.send = origSend;
              resolve(payload);
            }
          };
        });
        await fsp.writeFile(tokensPath, originalTokens.replace("c.blue500", "c.emerald500"));
        server.watcher.emit("change", tokensPath);
        await hmrUpdateReceived;

        const mainAfterTokenEdit = await server.transformRequest("/src/main.ts");
        assert.ok(mainAfterTokenEdit?.code);
        assert.notEqual(
          mainAfterTokenEdit.code,
          mainTransformed.code,
          "Expected transformed /src/main.ts to update after tokens.ts color edit",
        );
        const devCssAfterTokenEdit = await server.transformRequest("virtual:lusx.css");
        assert.ok(
          devCssAfterTokenEdit?.code.includes(EMERALD_500_OKLCH),
          "Expected emerald500 rule in dev virtual:lusx.css after tokens.ts edit",
        );
        assert.equal(
          devCssAfterTokenEdit?.code.includes(BLUE_500_OKLCH),
          false,
          "Expected stale blue500 rule to be removed from dev virtual:lusx.css",
        );
      } finally {
        await server.close();
        await fsp.writeFile(tokensPath, originalTokens);
      }

      // 6. Run Vite 8 production Build 1 via consumer's installed vite CLI (brand = c.blue500).
      const outDir1 = path.join(appDir, "dist-1");
      execFileSync(viteBin, ["build", "--outDir", outDir1, "--emptyOutDir"], {
        cwd: appDir,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "pipe"],
      });

      const html1 = await fsp.readFile(path.join(outDir1, "index.html"), "utf8");
      const cssHref1 = extractStylesheetHref(html1);
      const cssPath1 = resolveHtmlAsset(outDir1, cssHref1);
      assert.ok(fs.existsSync(cssPath1), `Build 1 linked CSS does not exist on disk: ${cssHref1}`);
      assert.match(
        path.basename(cssPath1),
        /^lusx-[A-Za-z0-9_-]+\.css$/,
        `Expected content-hashed lusx CSS filename, got ${path.basename(cssPath1)}`,
      );
      const css1 = await fsp.readFile(cssPath1, "utf8");
      assert.equal(
        css1.includes("\n"),
        false,
        "Expected Lightning CSS minified production stylesheet",
      );
      assert.ok(css1.includes("display:flex"));
      assert.ok(css1.includes(BLUE_500_BUILT));
      assert.ok(css1.includes("var(--accent)"));
      assert.ok(css1.includes("padding-top:var(--x-"));
      assert.ok(css1.includes(SLATE_900_BUILT));
      assert.ok(css1.includes(AMBER_500_BUILT));
      assert.equal(css1.includes(EMERALD_500_BUILT), false);

      // 7. Edit src/tokens.ts color ONLY: c.blue500 -> c.emerald500, and run Build 2.
      await fsp.writeFile(tokensPath, originalTokens.replace("c.blue500", "c.emerald500"));

      const outDir2 = path.join(appDir, "dist-2");
      execFileSync(viteBin, ["build", "--outDir", outDir2, "--emptyOutDir"], {
        cwd: appDir,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "pipe"],
      });

      const html2 = await fsp.readFile(path.join(outDir2, "index.html"), "utf8");
      const cssHref2 = extractStylesheetHref(html2);
      const cssPath2 = resolveHtmlAsset(outDir2, cssHref2);
      assert.ok(fs.existsSync(cssPath2), `Build 2 linked CSS does not exist on disk: ${cssHref2}`);
      assert.match(
        path.basename(cssPath2),
        /^lusx-[A-Za-z0-9_-]+\.css$/,
        `Expected content-hashed lusx CSS filename, got ${path.basename(cssPath2)}`,
      );
      const css2 = await fsp.readFile(cssPath2, "utf8");
      assert.equal(
        css2.includes("\n"),
        false,
        "Expected Lightning CSS minified production stylesheet",
      );
      assert.ok(css2.includes(EMERALD_500_BUILT));
      assert.equal(css2.includes(BLUE_500_BUILT), false);

      // Two builds differing only in CSS MUST produce two DIFFERENT content-hashed CSS URLs.
      assert.notEqual(
        cssHref1,
        cssHref2,
        `Expected distinct content-hashed CSS hrefs across token change, both were ${cssHref1}`,
      );
      assert.notEqual(
        path.basename(cssPath1),
        path.basename(cssPath2),
        "Expected distinct CSS filenames across token change",
      );

      // 8. Verify built JS chunks contain ZERO traces of lusx/s / _uncompiled / _compiler / gleam.
      const forbiddenMarkers = [
        /lusx\/s\b/,
        /_uncompiled/,
        /_compiler/,
        /gleam/i,
        /fold_to_slot_entries/,
        /plan_module/,
        /CustomType/,
        /build\/dev\/javascript/,
      ];
      for (const outDir of [outDir1, outDir2]) {
        const jsFiles = (await listFilesRecursive(outDir)).filter((f) => f.endsWith(".js"));
        assert.ok(
          jsFiles.length >= 2,
          `Expected entry + lazy JS chunks in ${outDir}, got ${jsFiles.length}`,
        );
        for (const jsFile of jsFiles) {
          const code = await fsp.readFile(jsFile, "utf8");
          for (const re of forbiddenMarkers) {
            assert.equal(
              re.test(code),
              false,
              `Built JS bundle ${path.basename(jsFile)} leaked forbidden marker ${re}`,
            );
          }
        }
      }

      // 9. Execute built JS modules from Build 1 & Build 2 and verify dynamic multi-slot classes + vars.
      const runBuiltBundle = async (outDir, html, css) => {
        const entrySrc = extractModuleScriptSrc(html);
        const entryJsPath = resolveHtmlAsset(outDir, entrySrc);
        assert.ok(fs.existsSync(entryJsPath), `Missing entry JS: ${entrySrc}`);

        delete globalThis.__lusxExample;
        const hadDocument = "document" in globalThis;
        const prevDocument = globalThis.document;
        globalThis.document = {
          createElement: () => ({ relList: { supports: () => true } }),
          getElementById: () => null,
          getElementsByTagName: () => [],
          querySelectorAll: () => [],
        };
        try {
          await import(pathToFileURL(entryJsPath).href);
          const api = globalThis.__lusxExample;
          assert.ok(api, "Expected built main bundle to expose __lusxExample helpers");

          // Static inlineProps header.
          assert.equal(typeof api.headerProps.className, "string");
          assert.equal(api.headerProps.className.split(/\s+/).length, 3);
          assert.equal("style" in api.headerProps, false);

          // Dynamic multi-slot card: s.p(6) -> 4 padding vars ("1.5rem") + color(var(--accent)) + bg(brand).
          const card = api.renderCard(6);
          const cardClasses = card.cardProps.className.split(/\s+/).filter(Boolean);
          assert.equal(cardClasses.length, 6);
          assert.ok(card.cardProps.style, "Expected dynamic --x-* style vars");
          const varEntries = Object.entries(card.cardProps.style);
          assert.equal(varEntries.length, 4, "Expected 4 dynamic padding vars for s.p(pad)");
          for (const [varName, value] of varEntries) {
            assert.match(varName, /^--x-/);
            assert.equal(value, "1.5rem");
            assert.ok(
              css.includes(varName),
              `Expected dynamic CSS var ${varName} to be referenced in emitted CSS`,
            );
          }
          for (const cls of cardClasses) {
            assert.ok(css.includes(`.${cls}`), `Expected emitted CSS to contain class .${cls}`);
          }
          assert.equal(card.resolved.vars.length, 4);
          assert.equal(card.cardAttrs.class, card.cardProps.className);
          assert.equal(
            card.cardAttrs.style.split(";").length,
            4,
            `Expected 4 CSS var declarations in cardAttrs.style, got ${card.cardAttrs.style}`,
          );

          // Dynamic import of LazyPanel chunk.
          const lazy = await api.loadLazyPanel(12);
          assert.equal(typeof lazy.panel.class, "string");
          assert.ok(lazy.panel.class.split(/\s+/).length >= 5);
          assert.equal("style" in lazy.panel, false);
          assert.equal(typeof lazy.badge.class, "string");
          assert.equal(typeof lazy.badge.style, "string");
          const badgeVars = lazy.badge.style.split(";");
          assert.equal(
            badgeVars.length,
            4,
            "Expected 4 dynamic padding vars in LazyPanel inlineAttrs",
          );
          for (const decl of badgeVars) {
            const [name, val] = decl.split(":");
            assert.match(name, /^--x-/);
            assert.equal(val, "12px");
            assert.ok(css.includes(name), `Expected LazyPanel CSS var ${name} in emitted CSS`);
          }

          return card;
        } finally {
          if (hadDocument) globalThis.document = prevDocument;
          else delete globalThis.document;
        }
      };

      const card1 = await runBuiltBundle(outDir1, html1, css1);
      const card2 = await runBuiltBundle(outDir2, html2, css2);
      assert.notEqual(
        card1.cardProps.className,
        card2.cardProps.className,
        "Expected card bg class hash to change after editing src/tokens.ts color",
      );
    } finally {
      delete globalThis.__lusxExample;
      await fsp.rm(tmpRoot, { recursive: true, force: true });
    }
  });
});
