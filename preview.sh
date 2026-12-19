#!/bin/bash
# preview.sh: serve the rendered site at http://localhost:4321 (search needs a server; opening
# _site/index.html directly also works for browsing). If something already answers on that
# port and serves this site, say so and stop; if the port is taken by something else, use the
# next free port.
cd "$(dirname "$0")/_site" || exit 1
port=4321
while lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1; do
  if curl -s "http://localhost:$port/" | grep -q "Applied Program Evaluation Using Stata"; then
    echo "The site is already being served: open http://localhost:$port/"
    exit 0
  fi
  port=$((port + 1))
done
echo "Serving the site at http://localhost:$port/ (press Ctrl+C to stop)"
exec python3 -m http.server "$port" --bind 127.0.0.1
