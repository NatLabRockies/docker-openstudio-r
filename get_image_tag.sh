#!/usr/bin/env bash
# Computes the image tag from the Dockerfile R_VERSION and version.R VERSION_EXT.
# Sourced by deploy_docker.sh and merge_manifests.sh; sets IMAGETAG and DOCKER_REPO.
set -euo pipefail

IMAGETAG=skip
DOCKER_REPO=${DOCKER_REPO:-nrel/openstudio-r}

if [ "${GITHUB_REF}" == "refs/heads/develop" ]; then
    IMAGETAG="develop"
elif [ "${GITHUB_REF}" == "refs/heads/master" || "${GITHUB_REF}" == "refs/heads/arm-image" ]; then
    # Resolve the version statically so the manifest job can compute the same
    # tag as the build jobs without running the container.
    R_VERSION=$(grep -E '^ENV R_VERSION ' Dockerfile | awk '{print $3}')
    VERSION_EXT=$(grep -E "^VERSION_EXT='" version.R | sed "s/.*'\(.*\)'.*/\1/")
    if [ -z "${R_VERSION}" ]; then
        echo "ERROR: Could not determine R_VERSION from Dockerfile" >&2
        IMAGETAG=skip
    else
        IMAGETAG="${R_VERSION}${VERSION_EXT}"
        echo "Found Version: ${IMAGETAG}"
    fi
fi

# GITHUB_BASE_REF is only set on Pull Request events.
if [ -n "${GITHUB_BASE_REF:-}" ]; then
    IMAGETAG=skip
fi
