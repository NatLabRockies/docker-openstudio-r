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

merge() {
    local canonical=$1
    echo "Creating multi-arch manifest ${DOCKER_REPO}:${canonical}"
    docker buildx imagetools create \
        -t "${DOCKER_REPO}:${canonical}" \
        "${DOCKER_REPO}:${canonical}-amd64" \
        "${DOCKER_REPO}:${canonical}-arm64"
}

merge "${IMAGETAG}"
merge "latest"
if [ "${IMAGETAG}" == "develop" ]; then
    merge "develop"
fi

echo "Done merging multi-arch manifests for ${IMAGETAG}"
