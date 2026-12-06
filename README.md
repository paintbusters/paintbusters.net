# paintbusters.net

Source for [www.paintbusters.net](https://www.paintbusters.net/), the website for Paintbusters. They do interior and exterior painting, power washing, and deck, fence and concrete refinishing and cleaning.

The site is built with [Hugo](https://gohugo.io/) and served as static files from an nginx container.

## Project layout

| Path | Purpose |
|------|---------|
| `content/` | Page content in Markdown (home, about, exterior, interior, power-washing) |
| `layouts/` | Hugo templates |
| `static/` | Static files, including images in `static/img` |
| `archetypes/` | Templates for new content |
| `hugo.yaml` | Site configuration (title, contact info, menus) |
| `nginx/default.conf` | nginx config used in the container image |
| `Dockerfile` | Packages the built `public/` directory into an nginx image |
| `docs/plans/` | Planning notes |

## Local development

Requires [Hugo](https://gohugo.io/installation/) (extended edition). CI uses version 0.171.0.

```bash
hugo server -D      # live-reloading dev server at http://localhost:1313
hugo                # production build into ./public
```

To test the container locally:

```bash
hugo
docker build -t paintbusters .
docker run --rm -p 8080:80 paintbusters
```

Then open http://localhost:8080.

## Editing content

- Edit the Markdown files in `content/`.
- Update the phone number, email, social links and menus in `hugo.yaml`.

## Build and deployment

The workflow in `.github/workflows/` runs on every push to `master` and on manual dispatch:

1. Builds the site with Hugo.
2. Builds the Docker image and smoke-tests it. The test checks that nginx config is valid, pages load, redirects work and the 404 page returns a 404 status.
3. Pushes the image to GitHub Container Registry (`ghcr.io`).
4. Triggers a Watchtower webhook so the host pulls the new image.

Deploy needs the repository secrets `WATCHTOWER_TOKEN` and `WATCHTOWER_ENDPOINT`.
