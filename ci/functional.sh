#!/usr/bin/env bash

set -Eeuo pipefail

export CI_UID=$(id -u)
export CI_GID=$(id -g)

export COMPOSE_PROJECT_NAME="voting-ft-${BUILD_NUMBER}"

mkdir -p functional-reports

compose=(docker compose -f docker-compose.functional.yml)

cleanup() {
    status=$?

    "${compose[@]}" logs --no-color \
        > functional-reports/compose.log || true

    "${compose[@]}" ps -a \
        > functional-reports/containers.txt || true

    "${compose[@]}" down --volumes --remove-orphans || true

    exit "$status"
}

trap cleanup EXIT

echo "Starting functional testing environment"

"${compose[@]}" up -d --wait --wait-timeout 300 \
    redis db vote worker result selenium

"${compose[@]}" ps

echo "Executing Selenium functional tests"

"${compose[@]}" run --rm --no-deps test-runner sh -ec '
    python -m venv /tmp/test-venv

    /tmp/test-venv/bin/pip install \
        pytest==8.3.5 selenium==4.38.0

    /tmp/test-venv/bin/python -m pytest -v \
        -p no:cacheprovider \
        --junitxml=/reports/functional.xml
'

test -s functional-reports/functional.xml

echo "Functional testing completed successfully"
