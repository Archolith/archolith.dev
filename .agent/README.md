# archolith.dev — Agent Docs

Start here, then read only the files below that the task needs; do not preload the whole directory.

## Files

| File | Purpose |
|------|---------|
| `architecture.md` | System design, data flow, tech stack, deployment, performance, config/env reference |
| `data_models.md` | Entities, DTOs, enums, converters, repository reference |
| `CHANGELOG.md` | Running log of changes, most recent first |
| `workflows/code_conventions.md` | Language-specific style and formatting rules |

## Deployment

The site is deployed as atomic releases to the Contabo VPS (ssh alias `contabo`, the cth.hosting gateway serving `/var/www/html/releases/archolith.dev/current`) with `scripts/deploy.ps1` (`-PlanOnly`, `-List`, `-Rollback [-To <id>]`). Cloudflare stays proxied. Moved back from SSD Nodes on 2026-12-08. See `architecture.md` → Deployment for the layout, verification and rollback details.

## Maintenance Rules

- Update `data_models.md` when any entity, DTO, or enum changes.
- Update `architecture.md` when adding services, integrations, or structural changes.
- Update the relevant workflow file when operational behavior changes.
- Add a `CHANGELOG.md` entry at the end of every session with meaningful changes.
  Format: `## YYYY-MM-DD — <short description>` with bullet points per file changed.
- Push to git regularly — at minimum at the end of each working session.
- Use conventional commit messages: `feat:`, `fix:`, `refactor:`, `chore:`, `docs:`.
- Only commit files worked on this session. Run `git diff --name-only` and `git status` before staging. Add files explicitly by path — never `git add .` or `git add -A`.
