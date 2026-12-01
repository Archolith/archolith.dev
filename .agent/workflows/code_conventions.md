# Code Conventions — archolith.dev

## Style

### HTML

- **Indent**: 2 spaces
- **Max line length**: None enforced, but keep CSS property lines readable
- **Doctype**: HTML5 (`<!DOCTYPE html>`)
- **Pages**: the product story stays in `index.html`. Standalone pages (`privacy.html`, the guides
  `mcp-memory-server.html`, `hermes-agent-memory.html`, `code-graph-memory.html`,
  `shared-agent-memory.html`, `claude-md-memory.html`) are plain static
  files with no routing. Guides share `pages.css`; each new page goes in `sitemap.xml` and the
  `$payloadItems` list in `scripts/deploy.ps1`.
- **Comments**: Use `<!-- ============ SECTION NAME ============ -->` separators

### CSS

- **Indent**: 2 spaces
- **Custom properties**: Define all colors, fonts, and spacing in `:root` CSS variables
- **Section comments**: Use `/* ============ SECTION NAME ============ */` separators
- **Naming**: BEM-like convention — `.block__element--modifier` where practical
  - `.nav__brand`, `.nav__links`, `.hero-copy__tagline`, `.stats__cell`, `.slab--primary`, `.slab--future`
- **State classes**: `.is-active`, `.is-passed`, `.is-future` — no `active` or `selected` standalone
- **Responsive**: Mobile-first breakpoints at 560px and 900px
- **Reduced motion**: Keep scroll-driven hero changes paired with `prefers-reduced-motion: reduce` behavior and skip smooth-scroll bindings when the preference is active
- **No preprocessors**: Pure CSS, no Sass/Less/PostCSS

### JavaScript

- **No framework**: Vanilla JS only
- **No modules**: Scripts loaded via `<script>` tags (no bundler)
- **IIFE pattern**: Use `void function() { ... }();` for each self-contained feature
- **No ES modules**: Keep browser compatibility broad
- **DOM manipulation**: Direct `document.getElementById`, `querySelector`, `classList`
- **Event handling**: `addEventListener` — no inline `onclick`

## Naming

| Element | Convention | Example |
|---------|------------|---------|
| CSS classes | BEM-like lowercase | `.hero-copy__layer-idx`, `.slab__badge--stable` |
| CSS custom properties | kebab-case with `--` prefix | `--f-display`, `--band-bg`, `--ink-mute` |
| JS variables | camelCase | `heroRoot`, `navLogo`, `activeLabel` |
| Data attributes | kebab-case | `data-layer="0"`, `data-logo="strata"`, `data-type="grotesk"` |
| SVG files | Numbered kebab-case | `01-k8-dropping-keystone.svg` |
| Screenshots | kebab-case, current public references only | `current-state-top.png`, `logo-comparison.png` |

## File Organization

```
archolith.dev/
├── index.html              # Main page (all sections + inline styles)
├── privacy.html            # Privacy notice (inline styles)
├── mcp-memory-server.html  # Guide: connect MCP clients (Claude Code, Codex, OpenCode)
├── hermes-agent-memory.html # Guide: Hermes Agent memory provider
├── code-graph-memory.html  # Guide: code graph + ANCHORED_TO memory
├── shared-agent-memory.html # Guide: one memory shared across agents
├── claude-md-memory.html   # Guide: CLAUDE.md / MEMORY.md vs a memory server
├── pages.css               # Shared styles for the guide pages
├── hero/
│   ├── archolith-hero.css  # Hero section styles (strata bands, scroll mechanics)
│   ├── ArcholithHero.js    # Hero mount point and initialization
│   ├── StrataField.js      # Full strata field orchestration (scroll events)
│   ├── StrataSlice.js      # Individual strata band component
│   └── sliceDefinitions.js # Live layer definitions; no TypeScript build step
├── logos/
│   ├── 01-k8-dropping-keystone.svg    # Keystone candidate
│   ├── 02-k2-minimal-keystone.svg     # Favicon-scale
│   ├── 03-k1-classic-keystone.svg     # Classic mark
│   ├── 04-doorway.svg                 # Doorway variant
│   ├── 05-strata-column.svg           # Mark in use
│   └── README.md                      # Logo ranking and notes
└── screenshots/
    └── *.png                         # Current public visual references only
```

## Testing

No automated test suite — this is a visual/interactive site. Validation approach:

- **Manual browser testing**: Chrome, Firefox, Safari at 3 breakpoints (560px, 900px, 1300px+)
- **Screenshot comparisons**: Keep only current public visual references in `screenshots/`; archive iteration captures outside `archolith.dev`
- **HTML validation**: Use W3C validator or browser dev tools
- **Accessibility**: Verify keyboard navigation, color contrast, and screen reader behavior
- **Performance**: Lighthouse audit for LCP, CLS, and FID
