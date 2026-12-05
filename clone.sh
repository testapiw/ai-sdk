#!/bin/sh
# Clones the module repositories next to this file for local development (go.work).
set -eu
cd "$(dirname "$0")"
for m in http logx metrics notify queue queue-nats scheduler; do
  [ -d "$m/.git" ] || git clone "git@github.com:testapiw/ai-sdk-$m.git" "$m"
done
