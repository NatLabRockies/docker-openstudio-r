#!/usr/bin/env bash
# Merges the arch-suffixed images pushed by deploy_docker.sh into canonical
# multi-arch manifests (e.g. nrel/openstudio-r:4.4.0-amd64 + -arm64 -> :4.4.0).
# Requires docker buildx (bundled with Docker CLI 19.03+).
#
# Required env: DOCKER_USER, DOCKER_PASS
set -euo pipefail

source "$(dirname "$0")/get_image_tag.sh"

if [ "${IMAGETAG}" == "skip" ]; then
    echo "Nothing to merge — not on a deployable branch"
    exit 0
fi

echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin

# 'latest' is built from this run's own images, so it can never combine two versions.
# The r image always updates 'latest' (openstudio does so only for stable releases).
docker buildx imagetools create \
    -t "${DOCKER_REPO}:${IMAGETAG}" \
    -t "${DOCKER_REPO}:latest" \
    "${DOCKER_REPO}:${IMAGETAG}-amd64" \
    "${DOCKER_REPO}:${IMAGETAG}-arm64"

echo "Done merging multi-arch manifests for ${IMAGETAG}"
