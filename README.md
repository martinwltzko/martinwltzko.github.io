# Portfolio

Source of [martinwltzko.com](https://martinwltzko.com): a static Astro site in English (`/en/`) and German (`/de/`). The root URL redirects to English.

## Development

Requires Node.js 20+.

```bash
npm install
npm run dev      # local server with live reload
npm run build    # static output in dist/
```

## Where things are

- `src/data/localization.ts`: texts of the home page, skills and earlier games
- `src/data/projects/*.ts`: one file per project page
- `src/components/Diagram.astro`: diagrams used on the project pages
- `src/scripts/physics-playground.ts`: drawing and cubes in the background
- `src/styles/global.css`: styles and the color theme of each project
- `public/media/`: screenshots and videos

## Images

Paths under `/images/...` are served from Cloudinary, with public IDs that match the local paths. Set `PUBLIC_IMAGE_CDN_BASE` to use another base, or to an empty value to use the local files. Paths under `/media/...` are always local.

## CV

```bash
npm run cv
```

Writes the German and English PDF to `public/cv/` with headless Edge. The text lives in `scripts/cv.mjs`. The files are public, so they leave out phone number, private mail and address. The script fails if a CV no longer fits on one page.

## Deployment

```bash
npm run deploy:check    # dry run
npm run deploy
```

The script commits and pushes open changes in this repository, builds the site and mirrors the source into `C:\Projects\GitHub\martinwltzko.github.io`. GitHub Actions there publishes it to GitHub Pages. It stops if the Pages repository has uncommitted changes, so always edit here. `docs/` and `.claude/` stay local.

## Docker

```bash
docker compose up --build                                # Nginx image on http://localhost:8080
docker compose --profile dev up --build portfolio-dev    # live reload on http://localhost:4321
```
