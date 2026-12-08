#!/usr/bin/env bash

# Shared configuration for local Arkhe deployments.
# Intended to be sourced by setup and testing scripts.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

ENV_FILE="${ENV_FILE:-.env}"

# Resolve relative environment file paths against
# the repository root, not the working directory.
if [[ "$ENV_FILE" != /* ]]; then
    ENV_FILE="$ROOT/$ENV_FILE"
fi

compose() {
    (
        cd "$ROOT"
        docker compose --env-file "$ENV_FILE" \
            -f compose/compose.yaml "$@"
    )
}

load_config() {
    local configuration endpoints

    command -v docker >/dev/null || {
        echo "[FAIL] Docker is required" >&2
        return 1
    }

    command -v jq >/dev/null || {
        echo "[FAIL] jq is required" >&2
        return 1
    }

    [[ -f "$ENV_FILE" ]] || {
        echo "[FAIL] Missing environment file: $ENV_FILE" >&2
        return 1
    }

    configuration="$(compose config --format json)" || {
        echo "[FAIL] Could not resolve Compose configuration" >&2
        return 1
    }

    endpoints="$(jq -er '
        def port($service):
            [
                .services[$service].ports[]
                | select(
                    .target == 8000 and
                    .host_ip == "127.0.0.1" and
                    .protocol == "tcp"
                )
            ]
            | if length != 1 then
                  error("Invalid port mapping for " + $service)
              else
                  .[0].published | tostring
              end
            | if test("^[0-9]+$") then
                  .
              else
                  error("Invalid published port for " + $service)
              end;

        [
            .name,
            port("sol-minter"),
            port("sol-resolver"),
            port("terra-minter"),
            port("terra-resolver")
        ] | @tsv
    ' <<< "$configuration")" || {
        echo "[FAIL] Could not extract deployment endpoints" >&2
        return 1
    }

    read -r DEPLOYMENT_NAME \
        SOL_MINTER_PORT SOL_RESOLVER_PORT \
        TERRA_MINTER_PORT TERRA_RESOLVER_PORT \
        <<< "$endpoints"

    export SOL_MINTER="http://localhost:${SOL_MINTER_PORT}"
    export SOL_RESOLVER="http://localhost:${SOL_RESOLVER_PORT}"
    export TERRA_MINTER="http://localhost:${TERRA_MINTER_PORT}"
    export TERRA_RESOLVER="http://localhost:${TERRA_RESOLVER_PORT}"
}

print_config() {
    echo "Deployment:     $DEPLOYMENT_NAME"
    echo "Sol minter:     $SOL_MINTER"
    echo "Sol resolver:   $SOL_RESOLVER"
    echo "Terra minter:   $TERRA_MINTER"
    echo "Terra resolver: $TERRA_RESOLVER"
}