# Paintbusters: PHP → Hugo Migration Plan

## Context
`old-php-site/` is a small hand-built PHP site (6 pages, 2 includes, 13 images) served by lighttpd with
`server.error-handler-404 = "/error-404.php"`. It will be replaced by the Hugo site at the repo root
(currently only `hugo.yaml`, `archetypes/default.md`, empty `content/ layouts/ static/ assets/ themes/`;
Hugo v0.171.0 installed). The new site runs as a Docker container behind Traefik. Decisions made:
**pretty URLs** (`/about/`) with old `.php` URLs 301-redirected, and **Markdown + frontmatter data** for
page bodies (no copied Bootstrap markup in content files).

---

## 1. Repository Audit & Dynamic Logic Check

| File | PHP blocks | Notes |
|---|---|---|
| `index.php` | `require './include/header.inc'` / `footer.inc` | 3 rounded-circle feature columns → links to the service pages |
| `about.php` | require header/footer | Prose + float-right image (`fence-stain.jpg`); has invalid `</img>` |
| `exterior.php` | require header/footer | Lead + 3 Bootstrap cards |
| `interior.php` | require header/footer | Lead + 2 Bootstrap cards |
| `power-washing.php` | require header/footer | Lead + 3 alternating image/text rows |
| `error-404.php` | `http_response_code(404);` + require header/footer | **Only non-include logic** |
| `include/header.inc` | none (plain HTML) | doctype, `<head>` (fixed title/description/keywords, Bootstrap 4.0.0 CDN), navbar (Home, About), jumbotron with phone/email |
| `include/footer.inc` | none | Contact, Services (`/exterior.php`, `/interior.php`, `/power-washing.php`), Facebook; jQuery/Popper/Bootstrap/FontAwesome 5.0.9 CDN scripts |
| `img/*.jpg` (13) | — | 12 referenced; `painted_lady_after.jpg` is unreferenced |

**Flagged items & Hugo equivalents**
- **404 status (`http_response_code(404)`) + lighttpd error handler** → `layouts/404.html` produces `public/404.html`; the nginx container serves it with `error_page 404 /404.html;` (real 404 status).
- **Navigation "active" state**: it isn't really dynamic. "Home" always has `<span class="sr-only">(current)</span>`, which is a bug. Replace it with Hugo menus and `.IsMenuCurrent`/`.HasMenuCurrent`, which add `active` + `aria-current="page"` to the right link.
- **Identical `<title>`/description on every page** (SEO weakness) → per-page `title`/`description` frontmatter, falling back to site params.
- **Hardcoded contact data** (phone/email duplicated in header + footer) → `params` in `hugo.yaml`.
- **Not present:** contact forms, dynamic years, sessions, server redirects, `.htaccess`. No other server-side behavior to replace.

## 2. Target Hugo Directory & Template Architecture

```
hugo.yaml                         # baseURL, title, menus, params, disableKinds
content/
  _index.md                       # home: features[] list, aliases [/index.php]
  about.md                        # markdown prose; params.image
  exterior.md                     # layout: cards; lead + cards[]
  interior.md                     # layout: cards; lead + cards[]
  power-washing.md                # layout: sections; lead + sections[]
layouts/
  _default/baseof.html            # <html>, head partial, header, {{ block "main" }}, footer, scripts
  _default/single.html            # generic page: h1, optional float image, .Content (About)
  _default/cards.html             # lead + card grid from .Params.cards
  _default/sections.html          # lead + alternating rows from .Params.sections (image side by index parity)
  index.html                      # home: feature columns from .Params.features
  404.html                        # "Page Not Found" text from error-404.php
  partials/head.html              # meta, title, description, keywords, canonical, CSS (+ per-page extra CSS)
  partials/header.html            # navbar (menu "main") + jumbotron (site params)
  partials/footer.html            # contact, services (menu "footer"), social
  partials/scripts.html           # CDN JS (+ per-page extra JS)
static/
  img/                            # all 13 images copied unchanged
Dockerfile, nginx/default.conf    # deployment (Phase 5)
```
(These `_default/` + `partials/` paths are the ones you asked for and Hugo 0.171 still supports them. Hugo's newer layout names, such as `layouts/_partials/` and `home.html`, would also work. They aren't required.)

**hugo.yaml additions**
- `disableKinds: [taxonomy, term, rss]`: the old site has no tags or feeds, and this removes the stray `public/categories`/`tags` output. Keep `sitemap`.
- `params`: `description`, `keywords`, `phone: "(618) 558-5813"`, `email: info@paintbusters.net`, `facebook: https://www.facebook.com/paintingandpowerwash/`.
- `menus.main`: Home `/` (w1), About `/about/` (w2). `menus.footer`: Exteriors, Interiors, Power Washing (pageRef-based so they follow URL changes).

**Header/footer → baseof + partials**
- `header.inc` lines 1–13 go to `partials/head.html`. Lines 15–51 (nav + jumbotron + opening `<main>`) go to `partials/header.html`. `baseof.html` owns `<main role="main">…</main>` so tags are no longer split across files.
- `footer.inc` lines 3–27 go to `partials/footer.html`. Lines 29–32 go to `partials/scripts.html`.
- Per-page head handling in `head.html`:
  - `<title>`: home shows `site.Title`; other pages show `{{ .Title }} | {{ site.Title }}`
  - `<meta name="description">`: `{{ .Description | default site.Params.description }}`
  - `<link rel="canonical" href="{{ .Permalink }}">`
  - Extra assets: `range .Params.css` → `<link>`, `range .Params.js` in `scripts.html` → `<script>`. No page needs them today, but the hook exists.
- Body markup (cards, columns, rows) moves into the layouts above. Content files hold only text and data. Example `exterior.md`:
  ```yaml
  title: Exteriors
  description: Exterior house painting, staining, and gutter painting…
  layout: cards
  lead: We do whole house exteriors, fences, decks, …
  aliases: [/exterior.php]
  cards:
    - { title: Staining, image: /img/wood-restain.jpg, alt: Wood Staining, text: "Cleaning, brightening, and staining wood siding." }
    …
  ```

## 3. URL Preservation & SEO Mapping

| Legacy URL | New Hugo route | Content file |
|---|---|---|
| `/` and `/index.php` | `/` | `content/_index.md` |
| `/about.php` | `/about/` | `content/about.md` |
| `/exterior.php` | `/exterior/` | `content/exterior.md` |
| `/interior.php` | `/interior/` | `content/interior.md` |
| `/power-washing.php` | `/power-washing/` | `content/power-washing.md` |
| `/error-404.php` | n/a (404 page at `/404.html`) | `layouts/404.html` |
| `/img/*.jpg` | `/img/*.jpg` (unchanged) | `static/img/` |

**Redirect strategy (two layers)**
1. **Primary: Traefik `redirectRegex` middlewares, `permanent: true` (301)**, chained in this order (index first, or it would become `/index/`):
   - `php-index`: regex `^(https?://[^/]+)/index\.php(\?.*)?$` → `${1}/${2}`
   - `php-pages`: regex `^(https?://[^/]+)/([A-Za-z0-9_-]+)\.php(\?.*)?$` → `${1}/${2}/${3}`
   - In docker-compose labels, escape `$` as `$$`. `/error-404.php` becomes `/error-404/`, which correctly returns the 404 page.
2. **Fallback: Hugo `aliases`** in each page's frontmatter (`/about.php`, etc.; `/index.php` on `_index.md`). Hugo writes `public/about.php` containing a meta-refresh + `rel=canonical` to the new URL. nginx has no MIME type for `.php` and would offer it as a download, so the nginx config adds `location ~ \.php$ { default_type text/html; }` so the fallback still renders if the Traefik middleware is ever missing.
- `sitemap.xml` lists only the new URLs, and canonical tags on every page point to them. Internal links (nav, footer, home "More »" buttons) use the new URLs.

## 4. Asset & Path Migration
- **Images:** every reference is root-absolute (`/img/...`) in the page bodies, and there are no relative `images/` paths. Copying `old-php-site/img/` → `static/img/` keeps all paths valid as-is. Copy the unreferenced `painted_lady_after.jpg` too, in case external links point to it.
- **CSS/JS:** none local. All CDN (Bootstrap 4.0.0, jQuery 3.2.1 slim, Popper 1.12.9, Font Awesome 5.0.9 with SRI hashes). Keep these unchanged in the partials. Upgrading Bootstrap 5 / Font Awesome 6 is a separate change.
- **Internal links to rewrite:** `/about.php` (header nav), `/exterior.php`, `/interior.php`, `/power-washing.php` (footer + home buttons) → menu/`relref` URLs.
- **Markup fixes during move:** remove invalid `</img>` (about.php) and the hard-coded `sr-only (current)`.
- `baseURL` stays `https://www.paintbusters.net/`. Templates use `relURL`/`.RelPermalink` so `hugo server` works locally.

## 5. Phased Execution Checklist

**Phase 1: Scaffold & config**
1. Update `hugo.yaml` (params, menus, `disableKinds`). Delete stale `public/` output (it's gitignored).
2. Copy `old-php-site/img/*` → `static/img/`.

**Phase 2: Templates**
3. `partials/head.html`, `header.html`, `footer.html`, `scripts.html` from the include files, with params/menus substituted.
4. `_default/baseof.html` wiring partials + `block "main"`.
5. `index.html`, `_default/single.html`, `_default/cards.html`, `_default/sections.html`, `404.html`.

**Phase 3: Content**
6. Create `_index.md`, `about.md`, `exterior.md`, `interior.md`, `power-washing.md` with title, description, aliases and data lists, transcribing text verbatim from the PHP files. Set `draft: false`. (The archetype defaults to `draft: true`.)

**Phase 4: Local verification**
7. `hugo` builds with no errors or warnings. Then run `hugo server` and click through every page and the 404 page.
8. Side-by-side compare with the old site (`php -S localhost:8000 -t old-php-site`, if PHP is installed) at desktop and mobile widths. Check the navbar collapse toggle (needs jQuery/Bootstrap JS) and the Font Awesome icons.
9. `grep -r '\.php' public/ --include=index.html` should return nothing (only alias files may mention `.php`). Check `public/sitemap.xml` and that the `<title>`/canonical differ per page.

**Phase 5: Deployment artifacts**
10. `Dockerfile`: multi-stage. Stage one runs `hugo --minify` with Hugo pinned to v0.171.0. Stage two copies `public/` into `nginx:alpine`.
11. `nginx/default.conf`: `error_page 404 /404.html;`, `absolute_redirect off;` (so the `/about` → `/about/` redirect doesn't leak the container port). ~~and the `.php` → `text/html` location~~ **Dropped, see Implementation Notes (alias output is a directory, so the rule can never match).**
12. Add the Traefik labels/dynamic config for the `php-index` + `php-pages` middlewares on the router (example in the README or compose snippet).

**Phase 6: Production verification**
13. `docker build` and run locally, then curl:
    - `curl -I /about.php` → `301 Location: /about/` (via Traefik), or `200` meta-refresh direct to nginx
    - (Direct to nginx, `/about.php` returns a `301` to `/about.php/`, which then serves the meta-refresh page. See Implementation Notes.)
    - `curl -I /nope` → `404` with the custom page
    - `curl -I /img/fence-stain.jpg` → `200`
14. After go-live, archive or remove `old-php-site/` (it is currently untracked).

---

## Implementation Notes & Deviations (Phases 1–5)

Status: Phases 1–5 are implemented, and each was committed separately on the `hugo-migration` branch (Phase 5 is written but uncommitted at the time of writing).
Phase 4 was only partly verified, and Phases 5–6 have **not been run**. The machine used had no PHP, Docker or nginx.

### Deviation: the nginx `.php` location was dropped (Section 3 layer 2, Phase 5 step 11)
The plan assumed Hugo writes each alias as a plain file (`public/about.php`) and that nginx would offer it as a download without a MIME type. In Hugo 0.171 each alias is written as a **directory**: `public/about.php/index.html`, containing a meta-refresh and `rel=canonical` to the new URL.

Consequences:
- A request for `/about.php` is a directory request, so nginx answers `301 → /about.php/` (relative, thanks to `absolute_redirect off`). It then serves `index.html` as `text/html`.
- The URL never ends in `.php` when it is served, so `location ~ \.php$ { default_type text/html; }` could never match. It was **not** added.
- The fallback therefore still works without any `.php`-specific config. The Traefik 301 remains the primary mechanism.
- **To verify in Phase 6:** `curl -IL <container>/about.php` should end at a `200 text/html` page that points to `/about/`.

### Other deviations and additions
- **Menus and params (Phase 1):** `params.description` and `params.keywords` were copied verbatim from the old `header.inc`. `menus.main`/`menus.footer` use `pageRef` as planned.
- **Per-page descriptions (Phase 3):** the plan called for per-page descriptions but didn't supply them. Descriptions for About, Exteriors, Interiors and Power Washing were newly written, so review the wording. The home page falls back to the site description.
- **Text normalization (Phase 3):** hard-wrapped paragraphs were rejoined, and double spaces after periods were collapsed. The wording is otherwise verbatim.
- **Frontmatter schema** used by the layouts:
  - `_index.md`: `features[]` with `title`, `image`, `alt`, `link`, `text`
  - `cards.html`: `lead`, `cards[]` with `title`, `image`, `alt`, `text`
  - `sections.html`: `lead`, `sections[]` with `title`, `image`, `alt`, `text`. The image side alternates by index parity, with the image on the left for even indices.
  - `single.html`: optional `image` and `imageAlt`
- **404 page:** `layouts/404.html` takes its text from `error-404.php`. Hugo's default 404 title ("404 Page not found | Paintbusters") is used in `<title>`.
- **Extra files not in the plan:**
  - `.dockerignore`: excludes `.git`, `old-php-site`, `docs`, `public` and similar.
  - `docker-compose.example.yml`: the Traefik label example for step 12. It has `$` escaped as `$$` and the middleware order from Section 3.
- **nginx addition:** `location = /404.html { internal; }` stops the error page being fetched directly. This is untested.
- **Dockerfile:** assumes the image `ghcr.io/gohugoio/hugo:v0.171.0` exists. This is untested.

### Verified so far
- `hugo` and `hugo --minify` build with no errors or warnings, producing 7 pages and 5 alias files.
- Under `hugo server`, all 5 pages and `/img/fence-stain.jpg` return 200, `/nope` returns 404, and `/about.php` returns 301.
- No generated `index.html` links to a `.php` URL. A script found no broken root-absolute links.
- `sitemap.xml` lists only the 5 new URLs, and every page has a unique `<title>` and canonical link.
- The navbar `active`/`aria-current` state is correct on `/about/`.

### Still open
- Visual and responsive comparison with the old site: navbar collapse toggle, Font Awesome icons, and desktop and mobile layouts (Phase 4 step 8).
- Phase 5 artifacts: `docker build`, the nginx config and the Traefik YAML have never been run or syntax-checked.
- Phase 6: all production verification, and archiving or removing `old-php-site/`.
