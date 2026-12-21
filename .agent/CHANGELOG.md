# Changelog — archolith.dev

## 2026-12-08 — Deploys go to the OVH host

- `scripts/deploy.ps1` default `-Target` is now `ovh` (was `contabo`), changed later the same day as the entry below.

## 2026-12-08 — Deploys go to Contabo again

- `scripts/deploy.ps1` defaults: `-Target contabo`, `-SiteRoot /var/www/html/releases/archolith.dev`. The release
  tree (current `bd5e22f`) was copied from SSD Nodes unchanged and the Cloudflare A record moved back to Contabo;
  the cth.hosting gateway serves `/srv/static/releases/archolith.dev/current` (cth.hosting 503f196). Why: SSD Nodes
  vCPUs measured about 1/10 desktop speed. `-List` verified against Contabo; live content byte-identical.

## 2026-12-06 — Atomic release deploy to the SSD Nodes host

- `scripts/deploy.ps1` rewritten: builds the payload, a tar, a per-file sha256 manifest and a JSON
  record; uploads via `ssh`/`scp` to the `ssdnodes` alias; adds `-Target`, `-SiteRoot`, `-Keep`,
  `-Rollback [-To]`, `-List`; drops the in-place copy, prune and `-SkipPrune`.
- New `scripts/remote-release.sh` (`activate`, `rollback`, `list`): flock, sha256 verification,
  atomic `current` symlink switch, Caddy check with auto-revert, pruning that keeps current and previous.
- New `scripts/test-remote-release.sh`: offline self-test (uses `REMOTE_RELEASE_SKIP_HTTP=1`, test only).
- `architecture.md` Deployment section and `README.md` Deployment paragraph rewritten for the new host;
  the Contabo copy is kept frozen as the DNS rollback target.

## 2026-12-01 — Two more guide pages from trend research

- New `shared-agent-memory.html` (one memory across Claude Code, Codex, OpenCode, Hermes instead of
  export/import) and `claude-md-memory.html` (what CLAUDE.md / MEMORY.md files do well, what a
  memory server adds).
- `code-graph-memory.html`: title, description and a lede paragraph use "codebase memory" and
  "knowledge graph memory". Guide navs, index footer, sitemap, deploy payload and docs updated.
  Source: `IdeaProjects/.agent/reviews/archolith-search-demand-2026-12-01.md`.

## 2026-12-01 — Guide pages for search terms (prototype)

- New pages: `mcp-memory-server.html` (Claude Code, Codex, OpenCode, any stdio client),
  `hermes-agent-memory.html` (the Hermes MemoryProvider plugin) and `code-graph-memory.html`
  (`ANCHORED_TO` memory beside the code graph; says plainly that a dedicated code-graph server
  such as codebase-memory-mcp is ahead on code intelligence). Shared styles in `pages.css`.
- `index.html`: title and description now say "MCP memory server" and "context engineering";
  links to the guides from the code-graph slab, the install section and the footer.
- `sitemap.xml`, `scripts/deploy.ps1` payload, `code_conventions.md` (single-page rule replaced)
  and `architecture.md` (guide sources) updated. Source: the 2026-12-01 search-demand research.

## 2026-11-29 — Copy pass and fact sync to menhir 0.3.21

- Facts (checked against the v0.3.21 tag, not the README alone):
  - Versions 0.3.0/0.3.1 -> 0.3.21 (hero layer, system badge, footer, limitations heading).
  - Tools 62 -> 70 (`ALL_TOOLS`: 15 ingest + 8 recall + 5 conflict + 42 ops). menhir's README
    still says 62; resources stay 9.
  - Erasure limitation rewritten for provenance-based deletion (#423); old text said entities
    and facts are always left behind.
  - Install note: `menhir up` stops when no model is reachable, the 92 MB rerank download, and
    the explorer being off until `MENHIR_EXPLORER_ENABLED=true`. Stack row: graphiti-core
    0.32.1.post2. Compressed state no longer claims an LLM summary.
- Copy: removed slogan lines and cute labels ("The broken model", "hard-won", "not just
  resemblance", "every layer has a job", "The receipts", "your call", "Reach for it when"),
  cut em-dash asides, and stopped the hero recall card repeating the Ranking heading.
  "up to 4 graph signals" -> "4 signals beyond similarity" (recency is not a graph signal).
- Headings: section titles h3 -> h2, subheads h4 -> h3, demo pane titles h5 -> h3, so the
  outline under the hero h1 no longer skips levels. Styling is by class, so nothing moved.
- Hero cache key bumped to `20261129a` (sliceDefinitions.js changed). `README.md` content-sync
  notes now name 0.3.21 and 70 tools.

## 2026-11-29 — SEO basics: canonical, social cards, structured data, sitemap

- `index.html`, `privacy.html` - Canonical URL on both pages (also covers `/index.html`, which
  Caddy serves as a duplicate of `/`), Open Graph and Twitter card tags.
- `index.html` - JSON-LD `@graph`: Organization (Archolith), WebSite, and SoftwareSourceCode for
  menhir (repo, Python, Apache-2.0, PyPI). No version or ratings, so it cannot drift or overclaim.
- Deployed `3b5185a` with `scripts/deploy.ps1 -AllowDirty` (untracked `.agent/.gitignore` only): 0 pruned.
  Live check: both canonicals, og:image and JSON-LD served; robots.txt ends with the `Sitemap:` line
  after Cloudflare's managed block; googlebot_view flags only few-raw-links.
- `.agent/architecture.md` - Deployment table names the cth.hosting gateway as the Caddy that
  serves the site (same `/var/www/html/archolith-dev` path, verified by byte-matching the live files).
- `og-image.png` - 1200x630 hero screenshot (headless Chromium, dark scheme, reduced motion).
- `sitemap.xml`, `robots.txt` - Two-URL sitemap; origin robots.txt carries only the `Sitemap:`
  line, because Cloudflare prepends its managed AI-crawler rules to the origin file.
- `scripts/deploy.ps1`, `README.md` - The three new files are in the deploy payload (the prune
  step would otherwise delete them).
- Context: first traffic run (root `.agent/workflows/cloudflare-traffic-analysis/history.md`)
  found no canonical, sitemap, social tags or structured data, and crawlers asking for
  `/sitemap.xml`. The hero `<h1>` exists but is injected by JS; left as is.

## 2026-11-01 — Deployed for menhir 0.3.1; deploy script line-ending fix

Deployed `912219e` to the VPS: `ec973b1` plus a local `.gitattributes` commit that is not on
origin, so the site files match `ec973b1`. Run with `-AllowDirty` for an untracked `.agent/.gitignore`,
which is not in the payload.

- The upload worked but the post-upload step exited 1, leaving directories at 700 and
  `deploy-files.txt` publicly readable until its commands were run by hand: 0 stale files,
  permissions normalised, list removed.
- `scripts/deploy.ps1` — Strip carriage returns from the remote script. A CRLF checkout sent them
  to bash, where `cd` then failed on the path.
- `index.html` — Known limitations now names 0.3.1 and links menhir#411.

## 2026-11-01 — Fit the hero card above the fold

- `hero/` — The layer card now ends above the fold at 1440x900, so the typed state caveat is
  visible. Merged the crumb into the kicker, moved the measure into the card header, and cut
  each layer description to about two lines. The full text stays in the system section. Hero
  cache key bumped to `20261101b`.
- `AGENTS.md`, `logos/README.md`, `.agent/` — Record S5 as the mark in use, matching the site.
- `index.html` — Removed `.subhead:first-of-type`, which left the Ranking subheading flush against
  the table above it, and the inline margin that worked around it on Known limitations.
- `index.html` — Dropped the Automatic expiry and Beacon rows from Known limitations. Section 02
  already says delete is manual, and Beacon is not on the page otherwise; the README keeps Beacon.

## 2026-11-01 — Correct menhir copy for 0.3.0

Accuracy pass against menhir 0.3.0. Deploy only after 0.3.0 is on PyPI, because the page now
leads with `pip install archolith-menhir`.

- `index.html`, `hero/` — Lifecycle no longer claims automatic expiry. 62 tools, v0.3.0, Neo4j
  5.26+, the Graphiti fork, no Gemini. Install leads with PyPI and `menhir up`; clients use the
  stdio bridge. Docker is labelled a test stack and loses `--build`. New known limitations
  table. Dropped the stale test count, "0 manual graph upkeep" and the evidence-artifact line.
  Footer Docs links to real docs. Hero cache key bumped to `20261101a`.
- `README.md`, `AGENTS.md` — Install path, content-sync method, indent rule, stale pre-launch line.
- Site now covers menhir only: removed archolith-filter, skree, peira and context from the
  page, hero, footer and docs. The hero and system section keep five layers, now menhir's own
  (memory, typed state, recall, code graph, provenance); slice ids and CSS selectors renamed to match.
- Repositioned the headline from "graph memory" to "agent memory that shows its sources". Copy
  says a value can be checked, not that it is verified, because of menhir#169.
- Removed the origin IP from the repo's current files. `scripts/deploy.ps1` now reads
  `ARCHOLITH_VPS_HOST` or `-RemoteHost` and stops if neither is set. The IP remains in git history.

## 2026-08-10 — Mirror the menhir README onto the site

menhir went public (Apache-2.0, `github.com/Archolith/menhir`), and its README was rewritten
to cover lifecycle, scoring, the tool surface, install, and the stack. The site was still
carrying pre-launch copy that said the install path did not exist yet, plus two stale
figures. Brought the page in line with the README.

- `index.html` — Added three sections: **03 Lifecycle** (Session/Active/Compressed/Gone),
  **04 Ranking** (scoring formula, the four signals, the five preset weightings), and
  **09 Stack** (component/technology table). Added **07 Surface**, a six-group MCP tool
  catalog. Rewrote **08 Install** around the real menhir clone/run path, MCP client
  registration, the Docker option with its two path/LLM caveats, and a loopback-auth
  callout; the archolith-skree installers moved under a subhead there. Removed the hidden
  pre-launch quickstart section, whose commands (`python -m menhir`, `:8090`) no longer
  match the CLI. Renumbered every section and updated nav and footer to match.
- `index.html` — Corrected two stats: MCP tools 43 → 52, tests 900+ → 5,900+. Both were
  verified against the repo (`ALL_TOOLS`, `pytest --collect-only` reports 5964), not
  estimated. Footer now distinguishes the menhir Apache-2.0 license from the site's
  PolyForm NC.
- `hero/ArcholithHero.js` — Crumb changed from "Source-available · PolyForm NC ·
  Self-hosted" to "Apache-2.0 · Self-hosted · Neo4j + MCP", since the lead product is
  Apache-2.0 and the old crumb misdescribed it. Source and CTA links now point at the
  menhir repo rather than the org root.
- `hero/sliceDefinitions.js` — menhir detail copy refreshed to match the README, including
  the fourth recall signal (conflict).
- Hero asset `?v=` bumped to `20260810a`.
- `.agent/architecture.md` — Content-section list rewritten for the new structure, with a
  note that sections 01-09 track the menhir README and where each figure is verified.
- Upstream: fixed `menhir/README.md`, which had 43 tools in its architecture block against
  a runtime registry of 52.

Deployed `d67c73d` to the VPS. Prune removed 0 stale files, permissions normalised,
and the live page serves all four new section ids, the bumped `?v=20260810a` hero assets,
and the corrected figures. Cloudflare served the new assets without a manual purge.

Not verified: mobile rendering. Desktop at 1366px has no horizontal overflow and the tag
tree is balanced, but the 900px and 560px breakpoints for `.life`, `.tools`, `.gtable`, and
`.install-split` were written to match existing patterns and not opened in a browser.

## 2026-07-20 — First scripted deploy; webroot cleanup

Deployed commit `4b07a19` to the VPS. Origin had been serving a **June 3** build — the
three July commits were never pushed live, and `deploy.ps1` had never successfully run
(no `deploy-manifest.json` existed on the server).

- First run failed: the three favicons were `root:root`, so scp aborted the transfer.
  Removed and re-uploaded them as `thron`; second run completed clean.
- Removed orphaned files still being served after their removal from git:
  `hero/SliceAnnotations.js`, `logos/05a`-`05d`, `logos/showcase.html`,
  `logos/color-matrix.html`, `logos/README.md`. The deploy is additive and never prunes.
- **Closed a webroot exposure.** `/var/www/html/archolith-dev/archolith.dev/` held a full
  14 MB repo copy, publicly reachable — `.git/config`, `.git/HEAD`, `packed-refs`,
  `CLAUDE.md`, and `AGENTS.md` all returned 200, making the history clonable. Moved to
  `/home/thron/quarantine/archolith.dev-webroot-copy-20260720` (mode 700) rather than
  deleted, pending a decision on destroying it. No credentials were in the exposed config.
- Restored directory modes to 755/644 after scp reset them to 700.
- `privacy.html` now serves (was 404 in production despite being linked from the footer).
- No Cloudflare purge needed — the `?v=20260720a` bump made every hero asset a new cache
  key returning `MISS`.

Deploy behaviour and remaining gotchas recorded in `architecture.md`.

### Follow-up, same day — deploy script hardened, quarantine cleared

- `scripts/deploy.ps1` now mirrors deletions and repairs permissions itself, so the two
  manual chores above no longer recur. Verified end-to-end against a planted canary: a
  stale file, a stale nested directory, and a `hero/` reset to `0700` were all corrected
  in one run. The pass also caught a genuinely orphaned `hero/index.html` that had been
  serving publicly and is not in the repo.
- Deleted the quarantined webroot copy after verifying it was fully redundant: its HEAD
  (`cb08dc3`) is an ancestor of `main` and 13 commits behind, `git diff --ignore-all-space`
  reported zero real changes across all 34 "modified" files (pure CRLF/LF artifact from
  the Windows-to-Linux copy), and it held no `.env`, key, or secret. 14 MB reclaimed.

## 2026-07-20 — Reposition launch around `menhir`, demote `archolith-context`

Site previously led with `archolith-context` (the proxy) as the flagship and showed
`menhir` as a dimmed "coming" slab. Launch is menhir, so the narrative was inverted.

- `hero/sliceDefinitions.js` — rewrote all slices as **one layer per product**: L0 `menhir` (launch), L1 `archolith-filter`, L2 `archolith-skree`, L3 `archolith-peira`, L4 `archolith-context` (coming). Five slices, down from six. Layers name products; menhir's internals (code graph, lifecycle) are described inside its own slice rather than split across layers.
- `hero/ArcholithHero.js` — new headline ("Agents that / remember / their work."), tagline, brand kicker, and four beats; primary CTA now points at `#system` instead of the demo. Headline is hard-broken to three lines: the copy column renders ~348px at 64px bold, so any line longer than roughly "what they" wraps — keep replacement lines at or under that width or the headline silently grows a fourth line.
- `hero/archolith-hero.css` — realigned plate-texture selectors to the product slice ids (`surface`→`audit`, `memory`→`menhir`, `foundation`→`bench`, `proxy` reassigned to the blue plate). Removed the orphaned green `session`/`lifecycle` block. Textures are authored per accent color; accents were assigned to preserve each pairing. Note the pre-existing state was already mismatched — 3 of 6 slices had no texture at all — so all five now resolve.
- `index.html` — new `<title>` + meta description; problem section reframed from replay cost to cold-start memory loss (4 new stat cells); mechanism sequence retargeted from the 5-step proxy pipeline to the 5-step memory pipeline; architecture stack is one slab per product mirroring the hero order, leading with `menhir` badged `launch` and ending with `archolith-context` badged `coming`; demo reframed from token-cost comparison to cold-start-vs-recall; install heading now leads with menhir self-host requirements; hidden quickstart rewritten for menhir; footer tagline, product order, and docs links updated. Bumped hero cache-buster to `?v=20260720a`.
- `README.md`, `.agent/architecture.md` — product table and section descriptions updated to the new ordering.
- `.agent/data_models.md` — corrected the slice field list (it documented `description`/`layer`/`state`, none of which exist) and documented the `id` ↔ `data-slice-key` ↔ CSS-texture coupling.

**Not done:** no public install path for menhir — its README still says "Private — not currently open source", so the install section keeps the working archolith-skree commands and states that menhir's public install lands with the release. Demo figures are labelled illustrative rather than benchmarked.

## 2026-07-08 — Fix visible paths for launch readiness

- `index.html` — Fixed 3 install script URLs from `main`→`master` (default branch); changed 4 broken `github.com/Archolith/menhir` footer links to plain text (repo not public); fixed polyform license URL (removed trailing slash, was 404); fixed archolith-peira link to `ctharvey/archolith-bench`.
- `README.md` — Fixed umbrella link from `ctharvey/archolith` (404) to `Archolith/archolith-context`; fixed 3 install script URLs from `main`→`master`.

## 2026-07-08 — Align durable memory naming: `menhir` not `archolith-menhir`

- `index.html` — replaced 3 `archolith-menhir` references with `menhir` (architecture slab, footer products list, footer docs list).
- `hero/sliceDefinitions.js` — replaced `archolith-menhir` with `menhir` in memory layer note.

## 2026-07-08 — Public product rename to Archolith Skree

- Verified site already uses `archolith-skree` in system section, install section, footer, and README.
- Remaining `archolith-mcp-audit` references are all GitHub repo URLs (allowed per compatibility contract).
- Quickstart section remains hidden; Gemini CLI deprecation note preserved in install copy.

## 2026-07-08 — archolith-skree installer copy

- `index.html` — added a visible install section for the new archolith-skree one-command installer covering Claude Code, Codex, and OpenCode while leaving the broader context quickstart hidden.
- `README.md` and `.agent/architecture.md` — documented the public audit installer copy and current content-section order.

## 2026-07-07 — Launch readiness cleanup and git-first deploy

- `index.html` — removed unsupported proxy headline numbers, replaced dead launch links, applied `archolith-<name>` public labels, removed public first-run prompts, removed Google Analytics, linked privacy notice, added hero asset cache-busting, and added a main landmark with a skip-to-content link.
- `hero/ArcholithHero.js` and `hero/archolith-hero.css` — added reduced-motion behavior that disables scroll/key-driven hero motion and renders the strata as a static layout.
- `.agent/architecture.md` and `README.md` — replaced stale PageSpeed TBD entries with a 2026-07-07 local Lighthouse baseline.
- `screenshots/` — kept four current public visual references and moved 40 design-iteration PNGs to the umbrella archive.
- `logos/` — kept the five named logo candidates plus `README.md` and moved 4 exploration variants plus 2 logo utility HTML files to the umbrella archive.
- `privacy.html` — added privacy notice disclosing Cloudflare analytics/logging and no-sale/no-sharing posture.
- `hero/ArcholithHero.js` and `hero/sliceDefinitions.js` — updated CTA targets, evidence-pending copy, and public family labels.
- `hero/sliceDefinitions.ts` — deleted dead diverged TypeScript design artifact; `sliceDefinitions.js` is the live source of truth.
- `hero/SliceAnnotations.js` — deleted dead annotation script and removed unused annotation CSS/docs references.
- `scripts/deploy.ps1` — added git-first static deploy script with payload preview and clean-tree guard.
- `README.md`, `.agent/architecture.md`, `.agent/data_models.md`, and `.agent/workflows/code_conventions.md` — documented the deploy script, current analytics posture, launch-state constraints, hero asset cache-busting rule, reduced-motion behavior, Lighthouse baseline, screenshot/logo curation rules, and live JS-only hero data source.

## 2026-07-05 — Correct experimental positioning and Menhir naming

- Replaced `archolith-memory` references with `menhir` across the homepage, hero, logo matrix, and docs.
- Removed unsupported predictive-prefetch claims and labeled graph-assembled context as experimental.
- Updated contributor and repository documentation for the current static-site workflow and product surface.

## 2026-06-03 — Perf: self-host fonts, fix CLS, non-blocking font load

- `fonts/` — added 38 WOFF2 files (5 families, latin + latin-ext subsets, 839 KB total)
- `fonts/fonts.css` — self-hosted @font-face declarations replacing Google Fonts CDN
- `index.html` — removed `preconnect` hints and Google Fonts `<link>` tags; replaced with `<link rel="stylesheet" href="fonts/fonts.css">`
- `index.html` — added `#archolith-hero-root { min-height: 430vh }` (desktop) and `calc(100vh + 620px)` (mobile <980px) to eliminate CLS from JS-mounted hero
- `yawn.deploy/Caddyfile` — set `Cache-Control: public, max-age=31536000, immutable` for `.woff2/.woff/.ttf` files on `archolith.dev`

## 2026-06-03 — Docs: update architecture.md and README with deployment and performance details

- Updated `architecture.md` with VPS deployment section (paths, Caddy config, DNS/TLS, Cloudflare cache notes, deploy workflow, pre-launch state)
- Updated `architecture.md` with performance optimizations section (preload, defer, DOMContentLoaded, PageSpeed baseline, remaining opportunities)
- Updated `architecture.md` product list from three to four (context, rtk, bench, filter)
- Updated `architecture.md` data flow to reflect deferred scripts and DOMContentLoaded
- Updated `architecture.md` content sections to note hidden quickstart and neutralized links
- Updated `architecture.md` external dependencies to reflect GA and remove stale GitHub link
- Updated `README.md` with deployment reference pointer

## 2026-06-02 — VPS deployment, content updates, pre-launch neutralization, performance optimizations

- Deployed site to VPS at `/var/www/html/archolith-dev/` via Caddy `file_server`
- Added `archolith.dev` Caddyfile block with security headers and `@assets` cache-control
- Obtained Let's Encrypt cert (grey-cloud DNS dance, then re-enabled Cloudflare proxy)
- Updated site content: four packages, archolith-bench slab, updated context/RTK/mechanism slabs
- Neutralized all outbound links → `href="#"` for pre-launch
- Hidden quickstart section via `display:none`
- Added Google Analytics gtag.js tag (G-4MPBP8827S)
- Performance optimizations: preload fonts CSS, preload nav logo SVG, defer hero scripts, consolidate inline JS into DOMContentLoaded
- Commits: fee8aaf, c98d5e4, 3d7fe9b, 2f9d0d3

## 2026-05-23 — Agent scaffolding and docs population

- Added `.agent/` directory with full project documentation (README, architecture, data_models, code_conventions, CHANGELOG)
- Added LLM instruction files (CLAUDE.md, AGENTS.md, gemini.md, QWEN.md, .cursorrules, .windsurfrules, .clinerules, .github/copilot-instructions.md)
- Added `.githooks/pre-push` and configured `core.hooksPath`
- Populated all `.agent/` docs with real project content

## Prior — Homepage v05

- v05 bold color refinement pass (screenshots: v05-bold-L0 through v05-bold-L5)
- v04 color exploration (screenshots: v04-color-L0 through v04-color-L5)
- v03 texture + split scroll refinement (screenshots: v03-tex, v03-split)

## Prior — Homepage v02

- Scroll-excavation hero with strata bands
- Nav bar and hero integration
- Initial responsive breakpoints

## Prior — Homepage v01

- Initial single-page site with problem, mechanism, architecture, demo, quickstart, footer sections
- Logo system with 5 SVG candidates
- Type system switcher (3 presets)
- Screenshot documentation (v02-hero, v02-live)
