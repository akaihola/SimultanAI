# Everything on one PC

This document describes how to run the server, the example web page and the microphone on the event PC itself and publish them through a tunnel, step by step.

No container host is involved: the system is online only while `client/standalone.sh` runs, and the provider bills only in that time.  
The steps use a [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/) and, with the routes in the dashboard, were tested on Linux only, not on macOS or Windows; any tunnel or reverse proxy that offers HTTPS and path routing works the same way.

## Prerequisites

Node 24, ffmpeg, `dd` and `curl` on the PC, the API key of the chosen provider and, for the tunnel, a Cloudflare account with a domain and `cloudflared` 2025.4.0 or later installed (the first with `--token-file`).

All the listeners' audio leaves through the PC's connection, about 32 kbit/s each: size the uplink on the audience.

## 1. Tunnel

The routes of the tunnel live either in the Cloudflare dashboard or in a file on the PC: follow **one** of the two, with a hostname no other tunnel or DNS record of the account uses, otherwise the DNS record cannot be created.

### Routes in the dashboard

In the Cloudflare dashboard: *Networking* → *Tunnels* → **Create Tunnel**, enter a name, **Create Tunnel**.

The next page shows the commands that connect the tunnel, with the token masked.  
Under *Setup Environment* choose **macOS** or **Debian**, even on another system: the token is the same for every choice, and these two show the command needed here (checked for these two only).  
The copy button next to *Or, run tunnel (manual)* copies `cloudflared tunnel run --token <token>` with the real token: save its last word, the token, in a file only your user can read.  
**Continue** stays disabled until the tunnel connects: run the copied command in a terminal, press **Continue** and stop the command with ctrl-C.

Then open the tunnel from the list and, with **Add route** → *Published application*, add two routes for the same hostname, **in this order**:

| Subdomain + Domain | Path | Service URL |
|---|---|---|
| `<public host>` | `^/(listen\|info)$` | `http://localhost:8000` |
| `<public host>` | empty | `http://localhost:3000` |

The first one sends the listeners' WebSocket and the page's own `/info` call to the server, the second one everything else to the page.  
`/ingest` is not routed on purpose: the microphone is on the same PC and reaches the server on `localhost`, so the ingest is not reachable through the tunnel.

The dashboard changes often: these are the names as of 29 November 2026.

### Routes in a file

Create the tunnel from the command line instead:

```bash
cloudflared tunnel login                              # authorizes the domain in the browser
cloudflared tunnel create <name>                      # prints the tunnel id and writes its credentials file
cloudflared tunnel route dns <name> <public host>     # DNS record for the hostname
```

Copy [`client/cloudflared.example.yml`](../client/cloudflared.example.yml) outside the repository and fill in the tunnel id, the absolute path of the credentials file that `create` printed, and the hostname: the routes are the two of the table above.  
`cloudflared tunnel --config <file> ingress rule https://<public host>/listen` tells which route a URL takes, without connecting.

Only the file was checked, this way, with `cloudflared` 2026.10.3: the DNS record, the start of such a tunnel and the WebSocket through it were not tested.

## 2. Configuration

In the root `.env` (see `.env.example`) set, besides the provider key and the three secrets:

```
NEXT_PUBLIC_SERVER_URL=wss://<public host>
```

Only the origin, no path and no port.  
If `PORT` is not 8000, use the same value in the first route.

## 3. Start

```bash
client/list-devices.sh                                                      # find the microphone
client/standalone.sh <device> -- cloudflared tunnel run --token-file <file> # everything, until ctrl-C
```

With the routes in a file the last command is `client/standalone.sh <device> -- cloudflared tunnel --config <file> run`.

The script installs the dependencies if missing, builds the page, starts the server and the page, runs what follows `--` as the tunnel, waits for `GET /health` and then streams the microphone with `client/send.sh`.  
It reads `PROVIDER`, `PORT` and `INGEST_TOKEN` from the root `.env`.  
Without `--` nothing goes through a tunnel: set `NEXT_PUBLIC_SERVER_URL=ws://localhost:<server port>` and open `http://localhost:3000`.  
The command after `--` must stay in the foreground: one that detaches is not stopped with the rest.

A ctrl-C stops the microphone first and everything else 17 s later, so the last sentence is translated in full; a second ctrl-C quits at once.

## Verification

Open `https://<public host>` on a phone: the language selector fills up with `TARGET_LANGS`, and **Listen** plays the translation with its subtitles.

- A Cloudflare error page (530, error 1033) means the tunnel is not connected: the script is not running, or `cloudflared` is still connecting (a few seconds, the first ones may fail and be retried).
- `no active source` means the page reaches the server but the microphone is not streaming.
- Cloudflare closes a WebSocket that stays silent, after 125 s in our test: a listener who connects before the microphone starts is dropped and the page reconnects by itself. With audio flowing it does not happen.
