# Deploy on Cloudflare Workers

This document describes how to deploy the project's example FE component to [Cloudflare Workers](https://developers.cloudflare.com/workers/) with the [OpenNext adapter](https://opennext.js.org/cloudflare), step by step, as an alternative to [Vercel](Vercel.md).

## Prerequisites

A Cloudflare account (no domain needed, the page gets a `workers.dev` address), Node 24 on the PC, the public domain of the server and the same `INFO_TOKEN` and `LISTEN_SECRET` set there.

## 1. API token

The deploy runs from the command line with a token limited to Workers, instead of a browser login to the whole account.

In the Cloudflare dashboard: profile icon → *API Tokens* (`https://dash.cloudflare.com/profile/api-tokens`) → **Create token**.

| Field | Value |
|---|---|
| Token name | any |
| Policies | the template **Edit Cloudflare Workers**: it adds a *Zone*, an *Account* and a *User* policy |
| Zone policy | **Delete policy**: it is needed only for routes and custom domains |
| Account policy | *Account* = your account, not *All accounts* |
| User policy | keep it: wrangler uses it to find the account |
| Token expiration | the shortest that covers your deploys, e.g. *7 days* |

**Continue to summary** opens a policy instead of the summary as long as that policy has no zone or account chosen.  
Then **Create Token**: the token is shown only once, save it in a file only your user can read.

The dashboard changes often: these are the names as of 29 November 2026.

## 2. Deploy

```bash
cd web
npm ci
export CLOUDFLARE_API_TOKEN=<token>
NEXT_PUBLIC_SERVER_URL=wss://<server domain> npm run deploy   # prints the https://simultanai-web.<subdomain>.workers.dev address
npx wrangler secret put INFO_TOKEN                            # asks for the value: same as on the server
npx wrangler secret put LISTEN_SECRET                         # same as on the server
```

For `<server domain>` set only the origin, no path and no port.  
`NEXT_PUBLIC_` values are inlined into the bundle at build time, so changing the server means a new `npm run deploy`; the two secrets instead stay on the Worker across deploys and never enter the bundle.  
Each `secret put` takes effect at once, with no new deploy. Until both are set the page cannot load the languages (`cannot reach server, retrying in 5 s`): set them before sharing the address.

Run it from a checkout with no `.env` files, neither in `web/` nor in the repository root.  
The adapter embeds the values of the `web/.env*` files in the Worker code, and `web/next.config.mjs` loads the root `.env` into the build.

`<subdomain>` is the `workers.dev` subdomain of the account, and the name of the Worker is `name` in `web/wrangler.jsonc`.  
On an account that has never used Workers, wrangler asks to register the subdomain during the first deploy. If it cannot pick the account by itself, also export `CLOUDFLARE_ACCOUNT_ID`.

`NEXT_PUBLIC_SERVER_URL=wss://<server domain> npm run preview` builds the same Worker and runs it on the PC without deploying; there the two secrets go in `web/.dev.vars`, one `NAME=value` per line.

## Verification

Open the `workers.dev` address: the language selector fills up with the server's `TARGET_LANGS`, and **Listen** shows `connected (<lang>), no active source` while no microphone is streaming.

- The selector stays empty (`/api/info` answers 502): the Worker cannot read the server's `/info`. Check the URL given to the build, `wss://`, no port, and that `INFO_TOKEN` matches.
- **Listen** shows `not authorized` (the server closed the connection with code 4001): `LISTEN_SECRET` differs from the server's.
- **Listen** keeps showing `disconnected, retrying` without ever connecting: `LISTEN_SECRET` is not set on the Worker.

For the full test with ffmpeg and a listener see the end-to-end test in [Railway.md](Railway.md), which you may need to adapt if you use something else.

## Limits

The free plan allows 100,000 requests a day per account and 10 ms of CPU per request; the files of the page (scripts, fonts, images) are served without counting.  
The audio does not pass through the Worker: each listener costs one page load, one `/api/info` and one ticket per connection.

CPU reported by `wrangler tail --format json` on the free plan on 29 November 2026:

| Request | CPU |
|---|---|
| page, first requests after a deploy | 157 to 186 ms |
| page, afterwards | 18 to 29 ms (8 requests) |
| `/api/info` | 4 to 10 ms, 116 ms the first time |
| ticket (the **Listen** button) | 16 ms |

All of the about 25 requests were answered, although the page is above the documented 10 ms.  
Cloudflare [tolerates](https://developers.cloudflare.com/workers/platform/limits/#cpu-time) a Worker that "infrequently runs over" the limit and answers with error 1102 one that exceeds it "consistently", without giving numbers: how the page behaves with an audience was not tested.  
On the paid plan the limit is 30 seconds.

## What was tested

On 29 November 2026, with wrangler 4.169.1, the adapter 1.20.19 and the server behind a Cloudflare Tunnel on another domain: the token as in step 1, the deploy from a checkout with no `.env` files, the secrets set after the first deploy, the language selector, **Listen** and live subtitles with a microphone streaming.

Not tested, taken from the documentation or the source code:

- the prompt of `wrangler secret put` (the values were piped in, or set with `wrangler secret bulk`) and secrets set before the first deploy
- the registration of the `workers.dev` subdomain on a new account, and `CLOUDFLARE_ACCOUNT_ID`
- `npm run preview` exactly as written above
- the three failures listed under Verification, and what the adapter does with `.env` files
- a custom domain. With one in the same Cloudflare zone as the server, `/api/info` depends on the `global_fetch_strictly_public` flag in `web/wrangler.jsonc`: without it the Worker's request to the server would not go through the public route
- more than a few requests at a time
