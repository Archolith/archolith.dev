# AGENTS.md

## Project Instructions For Coding Agents

1. Before making changes, read `.agent/README.md` and the files it routes you to for the task; do not preload the whole `.agent/` tree.
2. Start with `.agent/README.md` for project workflow and conventions.
3. Use `.agent/data_models.md` for entity and schema expectations.
4. Use `.agent/architecture.md` for system design and external API context.
5. Check `.agent/workflows/` for task-specific runbooks before executing operational actions.
6. If there is a conflict between code and `.agent` docs, call it out explicitly and ask for clarification.

## Scope

These instructions apply to the entire repository.

## Development

```bash
# Serve locally (any static file server)
python -m http.server 8080

# Or open directly
start index.html
```

No build step, no framework, no dependencies. Just HTML, CSS, and vanilla JavaScript.

## Code Style

- 4 spaces indent for JS and `hero/` CSS; 2 spaces for HTML and the inline CSS in `index.html`
- CSS custom properties in `:root` for design tokens
- Vanilla JS only — no frameworks
- Self-hosted fonts in `fonts/` with `Cache-Control: immutable`
- Fonts use WOFF2 format, latin + latin-ext subsets only

## Project-Specific Notes

- This is a **static marketing site** — single `index.html` with hand-written CSS and vanilla JS.
- Deployment target: atomic releases on the Contabo VPS, behind Cloudflare proxy (moved back from SSD Nodes 2026-12-08). Do not commit the origin IP; `scripts/deploy.ps1` reaches it through the `contabo` OpenSSH alias. Details: `.agent/README.md` and `.agent/architecture.md`.
- The hero animation (`hero/`) is the signature visual — scroll-excavation strata bands.
- Logo candidates are ranked in `logos/README.md`. The site's mark is S5 (`05-strata-column.svg`), shown in the nav and hero.
- The site covers `menhir` only. Other Archolith projects stay off it until they are ready.
- Cloudflare caches JS/CSS aggressively. Purge CF cache or wait for revalidation after deploys.
- No server-side state. No database. No API. Everything is client-side DOM and CSS toggles.
