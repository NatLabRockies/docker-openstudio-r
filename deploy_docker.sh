#!/usr/bin/env bash
# Tags the locally-built image with an arch suffix and pushes it.
# The canonical (multi-arch) tags are created later by merge_manifests.sh.
#
# Required env: DOCKER_USER, DOCKER_PASS
# Optional env: DEPLOY_ARCH (amd64|arm64, default amd64)
set -euo pipefail

source "$(dirname "$0")/get_image_tag.sh"
DEPLOY_ARCH=${DEPLOY_ARCH:-amd64}

if [ "${IMAGETAG}" == "skip" ]; then
    echo "Not on a deployable branch, this is a pull request or has been explicitly skipped"
    exit 0
fi

echo "Tagging image as ${IMAGETAG}-${DEPLOY_ARCH} and pushing to ${DOCKER_REPO}"

echo "$DOCKER_PASS" | docker login -u "$DOCKER_USER" --password-stdin

# Image has already been built from the previous step, so just tag and push it
# with an arch suffix. The canonical tag is assembled by the manifest job so
# parallel amd64/arm64 pushes never clobber each other.
ARCH_TAG="${DOCKER_REPO}:${IMAGETAG}-${DEPLOY_ARCH}"
docker tag openstudio-r:latest "${ARCH_TAG}"
docker push "${ARCH_TAG}"

if [ "${IMAGETAG}" == "develop" ]; then
    docker tag openstudio-r:latest "${DOCKER_REPO}:develop-${DEPLOY_ARCH}"
    docker push "${DOCKER_REPO}:develop-${DEPLOY_ARCH}"
fi

# The r image always maintains a 'latest' (unlike openstudio which only updates
# latest for stable releases).
docker tag openstudio-r:latest "${DOCKER_REPO}:latest-${DEPLOY_ARCH}"
docker push "${DOCKER_REPO}:latest-${DEPLOY_ARCH}"

echo "Done pushing ${DEPLOY_ARCH} artifacts for ${IMAGETAG}"
