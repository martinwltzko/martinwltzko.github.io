# Astro + Three.js Portfolio Starter

Container-ready portfolio starter designed for EasyPanel.

## Stack

- Astro (static output)
- Three.js hero scene
- Nginx runtime image
- Multi-stage Docker build

## Local Development

Requirements:

- Node.js 20+
- npm

Commands:

```bash
npm install
npm run dev
```

Build production output:

```bash
npm run build
```

## Image CDN

Portfolio images are served from Cloudinary by default to reduce load on the web server:

```text
https://res.cloudinary.com/deyhbmzlr/image/upload/portfolio/images/...
```

Local image paths in `src/data/projects/*.ts` and `src/pages/index.astro` are mapped to that Cloudinary base during build. The Cloudinary assets use stable public IDs matching the local paths under `portfolio/images/...`. To use another Cloudinary cloud, folder, or CDN, set `PUBLIC_IMAGE_CDN_BASE` during build. Set it to an empty value to use local `/images/...` paths.

## Docker

Production preview (Nginx static image):

```bash
docker compose up --build
```

Then open `http://localhost:8080`.

Hot reload development (Astro dev server in Docker):

```bash
docker compose --profile dev up --build portfolio-dev
```

Then open `http://localhost:4321`.

The `portfolio-dev` service uses bind mounts and polling so file changes reload reliably on Docker Desktop/Windows.

## GitHub Pages Deployment

The working source lives in this repository (`portfolio`). The public GitHub Pages repository lives at `C:\Projects\GitHub\martinwltzko.github.io`.

Run a dry run before publishing:

```bash
npm run deploy:check
```

Publish the site with one command:

```bash
npm run deploy
```

The deployment script commits and pushes any source changes in this repository, builds the project, mirrors the source into the GitHub Pages repository, creates a commit there, and pushes it to `main`. GitHub Actions in `martinwltzko.github.io` then runs `npm ci`, builds `dist`, and deploys that static output to GitHub Pages.

The script stops before copying anything when the GitHub Pages repository contains uncommitted changes. Make edits in this repository rather than directly in the Pages repository.

## Languages

- English: `/en/`
- German: `/de/`

The root URL redirects to English. Each localized page includes canonical and alternate-language metadata.

## EasyPanel Deployment

1. Create a new app from your Git repository.
2. Use the repository root as build context.
3. Keep the default Dockerfile path (`./Dockerfile`).
4. Expose port `80`.
5. Deploy.

EasyPanel will build the image, run the Nginx container, and serve the static `dist` output.

## Where to Customize

- Main page content: `src/pages/index.astro`
- Three.js hero logic: `src/scripts/hero-scene.ts`
- Global styles/theme: `src/styles/global.css`
