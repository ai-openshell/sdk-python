#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0

# kind-node-image.sh: the kind node image the E2E cluster runs, pinned by digest.
#
# Usage: kind-node-image.sh --print-key   print a cache key that changes with the pin
#        kind-node-image.sh --local-ref   print the local name start-gateway.sh runs
#        kind-node-image.sh --pull        pull the pinned image if it isn't local
#
# The image is on Docker Hub, which limits anonymous pulls per IP. Hosted
# runners share IPs, so CI caches the image (.github/workflows/e2e.yml) and pulls
# only on a cache miss, with retries. The pull tags the image with a local name
# that `docker save` and `docker load` keep, so a restored image needs no
# registry to resolve its digest, and kind finds it locally instead of pulling.
set -euo pipefail

# kind v0.31.0's default node image (`kind` in mise.toml). Update both together:
# https://github.com/kubernetes-sigs/kind/releases
upstream=kindest/node:v1.35.0@sha256:452d707d4862f52530247495d180205e029056831160e22870e37e3f6c1ac31f
digest=${upstream##*@sha256:}
local_ref=openshell-e2e/kind-node:${digest:0:16}

case ${1:-} in
--print-key) echo "kind-node-$digest" ;;
--local-ref) echo "$local_ref" ;;
--pull)
  if docker image inspect "$local_ref" >/dev/null 2>&1; then
    echo "Kind node image $local_ref is local."
    exit 0
  fi
  # The anonymous limit resets over minutes, not seconds: back off longer
  # each time.
  for delay in 15 30 60 120 0; do
    docker pull "$upstream" && break
    if [ "$delay" -eq 0 ]; then
      echo "ERROR: could not pull $upstream" >&2
      exit 1
    fi
    echo "Pull failed; retrying in ${delay}s ..." >&2
    sleep "$delay"
  done
  docker tag "$upstream" "$local_ref"
  ;;
*)
  echo "usage: $0 --print-key | --local-ref | --pull" >&2
  exit 2
  ;;
esac
