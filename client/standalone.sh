#!/usr/bin/env bash
# Runs the whole system on this PC: server, web page, an optional tunnel and the microphone.
# Usage: client/standalone.sh [device] [-- <tunnel command>...]
#   device: value printed by client/list-devices.sh, default = first system device
#   tunnel command: whatever publishes the local ports, e.g. cloudflared tunnel run (see docs/Standalone.md);
#     it must stay in the foreground, a command that detaches is not stopped with the rest
# Unlike the other client scripts it reads the root .env, the same file the server and the page load:
# PROVIDER, PORT and INGEST_TOKEN come from there.
# Needs Node 24 on the PC, on top of ffmpeg, dd and curl.
set -euo pipefail
cd "$(dirname "$0")/.."
USAGE="usage: standalone.sh [device] [-- <tunnel command>...]"
DEVICE=""
if [ $# -gt 0 ] && [ "$1" != -- ]; then DEVICE="$1"; shift; fi
if [ $# -gt 0 ]; then
  [ "$1" = -- ] || { echo "$USAGE" >&2; exit 1; }
  shift
fi

[ -f .env ] || { echo "missing .env: copy .env.example and fill it in" >&2; exit 1; }
# Read by Node itself, so quotes, comments and precedence are the ones the server applies
env_value() { node --env-file=.env -p "process.env.$1 ?? ''"; }
PROVIDER="$(env_value PROVIDER)"
PORT="$(env_value PORT)"
TOKEN="$(env_value INGEST_TOKEN)"
PROVIDER="${PROVIDER:-openai}" # same defaults as the server
PORT="${PORT:-8000}"

# Job control: each background job gets its own process group, so ctrl-C reaches only the microphone
# and the server stays up to translate the last sentence. On exit every group is killed as a whole
set -m
trap 'for pid in $(jobs -p); do kill -- "-$pid" 2>/dev/null || true; done' EXIT

[ -d server/node_modules ] || npm ci --prefix server
[ -d web/node_modules ] || npm ci --prefix web
# NEXT_PUBLIC_SERVER_URL is inlined at build time: building at every start keeps the page in line with the .env
npm run build --prefix web

(cd server && exec node --env-file=../.env src/index.ts) &
(cd web && exec npm start -- --port 3000) & # explicit: next start would take the server's PORT from the environment
JOBS=2
if [ $# -gt 0 ]; then "$@" & JOBS=3; fi

# Nothing is captured, and billed, until all of it is up: /health answers 200 only when the provider key and model
# respond (free call, no session opened), then the page, then the job count, which catches what the two cannot:
# a tunnel command that failed to start, or a port already taken, where whatever owns the port must not get the audio
curl -sf -o /dev/null --retry 15 --retry-delay 1 --retry-connrefused "http://localhost:${PORT}/health" ||
  { echo "the server on port ${PORT} is not healthy, see its log above" >&2; exit 1; }
curl -sf -o /dev/null --retry 15 --retry-delay 1 --retry-connrefused http://localhost:3000/ ||
  { echo "the page on port 3000 does not answer, see its log above" >&2; exit 1; }
[ "$(jobs -pr | wc -l)" -eq "$JOBS" ] ||
  { echo "the server, the page or the tunnel command has exited, see its error above" >&2; exit 1; }

STATUS=0
client/send.sh "$PROVIDER" "http://localhost:${PORT}/ingest" "$TOKEN" "$DEVICE" || STATUS=$?
# 5 s of INGEST_GRACE_MS and 10 s of draining on the server, plus a margin
echo "microphone stopped: the server gets 17 s to translate the last sentence (ctrl-C to quit now)"
sleep 17
exit "$STATUS"
