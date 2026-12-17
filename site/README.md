# Soda Website (`soda.stratinator.com`)

Pure static HTML + CSS (no build step). Before deploying, copy `docs/images/soda-light.png` and `docs/images/soda-dark.png` into `site/images/` and replace `OWNER` in `index.html` with your GitHub username.

- **Cloudflare Pages:** connect this repo, leave build command blank, set build output directory to `site`, and attach custom domain `soda.stratinator.com`.
- **Cloudflare Workers Static Assets:** deploy with `npx wrangler deploy --assets=site --name soda-site` and bind the `soda.stratinator.com` route/domain in Cloudflare.
