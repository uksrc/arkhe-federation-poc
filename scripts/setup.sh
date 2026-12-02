
#!/usr/bin/env bash
set -euo pipefail

# Configure Sol -> Terra shoulder delegation.
# Run from anywhere within the repository.
#
# This script is intended for the synthetic PoC
# namespace, not a production Arkhe installation.

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

NAAN="99999"
ORG="Federation Organisation"
COMMITMENT="permanent-dynamic"
TERRA_MINTER="${TERRA_MINTER:-http://localhost:8357}"
TERRA_RESOLVER="${TERRA_RESOLVER:-http://localhost:8358}"
SOL_RESOLVER="${SOL_RESOLVER:-http:localhost:8258}"


compose() {
    (
        cd "$ROOT"
        docker compose --env-file .env \
            -f compose/compose.yaml "$@"
    )
}

arkhe() {
    local service="$1"
    shift

    compose exec -T "$service" arkhe "$@"
}

fail() {
    echo "[FAIL] $*" >&2
    exit 1
}

pass() {
    echo "[PASS] $*"
}

# Look up a shoulder and return:
# numeric_id status organisation
shoulder_record() {
    local service="$1"
    local shoulder="$2"
    local records

    records="$(arkhe "$service" shoulder list --naan "$NAAN")" ||
        return 1

    awk -v name="${NAAN}${shoulder}" '
        $2 == name {
            print $1, $3, substr($0, index($0, $4))
        }
    ' <<< "$records"
}

# Look up an organisation within the configured NAAN.
# Return: numeric_id status commitment
manager_record() {
    local service="$1"
    local organisation="$2"
    local records

    records="$(arkhe "$service" manager list)" ||
        return 1

    awk -v naan="$NAAN" -v org="$organisation" '
        {
            name = $5
            for (i = 6; i <= NF; i++)
                name = name " " $i

            if (index($2, naan "/") == 1 && name == org)
                print $1, $3, $4
        }
    ' <<< "$records"
}

ensure_naan() {
    local service="$1"
    local records

    records="$(arkhe "$service" naan list)" ||
        fail "$service: could not inspect NAANs"

    if awk -v naan="$NAAN" '
        $1 == naan { found=1 }
        END { exit !found }
    ' <<< "$records"; then

        pass "$service: NAAN already registered"
    else
        arkhe "$service" naan add "$NAAN" "$ORG" ||
            fail "$service: could not register NAAN"

        pass "$service: NAAN registered"
    fi
}

ensure_shoulder() {
    local service="$1"
    local shoulder="$2"
    local expected_org="$3"

    local record shoulder_id status organisation
    local manager manager_id manager_status commitment

    record="$(shoulder_record "$service" "$shoulder")" ||
        fail "$service: could not inspect shoulders"

    if [[ "$expected_org" != "none" ]]; then
        manager="$(manager_record "$service" "$expected_org")" ||
            fail "$service: could not inspect organisations"

        if [[ -n "$manager" ]]; then
            read -r manager_id manager_status commitment <<< "$manager"

            [[ "$manager_id" =~ ^[0-9]+$ ]] ||
                fail "$service: invalid manager ID"

            [[ "$manager_status" == "active" ]] ||
                fail "$service: organisation is not active"

            [[ "$commitment" == "$COMMITMENT" ]] ||
                fail "$service: unexpected organisation commitment"
        fi
    fi

    if [[ -z "$record" ]]; then
        if [[ "$expected_org" == "none" ]]; then
            arkhe "$service" shoulder add \
                "$NAAN" "$shoulder" ||
                fail "$service: shoulder creation failed"

        elif [[ -z "$manager" ]]; then
            arkhe "$service" onboard \
                "$NAAN" "$expected_org" \
                --shoulder "$shoulder" \
                --commitment "$COMMITMENT" ||
                fail "$service: organisation onboarding failed"

        else
            arkhe "$service" shoulder add \
                "$NAAN" "$shoulder" \
                --manager "$manager_id" ||
                fail "$service: shoulder allocation failed"
        fi

        pass "$service: $shoulder created"

        record="$(shoulder_record "$service" "$shoulder")" ||
            fail "$service: could not inspect new shoulder"
    fi

    read -r shoulder_id status organisation <<< "$record"

    [[ "$shoulder_id" =~ ^[0-9]+$ ]] ||
        fail "$service: invalid shoulder ID"

    if [[ "$expected_org" == "none" ]]; then
        [[ "$organisation" == "(no organisation)" ]] ||
            fail "$service: $shoulder unexpectedly has an organisation"
    else
        [[ "$organisation" == "$expected_org" ]] ||
            fail "$service: $shoulder has an unexpected organisation"
    fi

    if [[ "$service" == "terra-minter" ]]; then
        [[ "$status" == "active" ]] ||
            fail "$service: $shoulder is not active"
    else
        [[ "$status" == "active" || "$status" == "delegated" ]] ||
            fail "$service: unexpected shoulder status: $status"
    fi

    pass "$service: $shoulder configuration verified"
}

delegation_record() {
    local shoulder="$1"
    local document

    document="$(curl -fsS \
        --max-time 10 \
        -H 'Accept: application/json' \
        "$SOL_RESOLVER/.well-known/ark")" ||
        return 1

    jq -c --arg shoulder "${NAAN}${shoulder}" '
        .delegated_shoulders
        | if type != "array" then
              error("Invalid delegation inventory")
          else
              .[]
              | select(.shoulder == $shoulder)
          end
    ' <<< "$document"
}

ensure_delegation() {
    local shoulder="$1"
    local record shoulder_id status organisation
    local delegation minter redirect
    local expected_redirect

    expected_redirect="303 ${TERRA_RESOLVER}/ark:\$id"

    record="$(shoulder_record sol-minter "$shoulder")" ||
        fail "Could not inspect Sol shoulder"

    read -r shoulder_id status organisation <<< "$record"

    [[ "$shoulder_id" =~ ^[0-9]+$ ]] ||
        fail "Invalid Sol shoulder ID"

    delegation="$(delegation_record "$shoulder")" ||
        fail "Could not inspect delegation for $shoulder"

    minter=""
    redirect=""

    if [[ -n "$delegation" ]]; then
        minter="$(jq -r '.minter // empty' <<< "$delegation")"
        redirect="$(jq -r '.redirect // empty' <<< "$delegation")"
    fi

    # Reject conflicting destinations.
    if [[ -n "$minter" && "$minter" != "$TERRA_MINTER" ]]; then
        fail "$shoulder: conflicting minting destination: $minter"
    fi

    if [[ -n "$redirect" && "$redirect" != "$expected_redirect" ]]; then
        fail "$shoulder: conflicting resolution redirect: $redirect"
    fi

    # Configure minting delegation if necessary.
    case "$status" in
        active)
            arkhe sol-minter shoulder status \
                "$shoulder_id" delegated \
                --minter "$TERRA_MINTER" ||
                fail "$shoulder: minting delegation failed"

            pass "$shoulder: minting delegation configured"
            ;;

        delegated)
            [[ "$minter" == "$TERRA_MINTER" ]] ||
                fail "$shoulder: delegated minter missing or incorrect"

            pass "$shoulder: minting delegation already configured"
            ;;

        *)
            fail "$shoulder: unexpected status: $status"
            ;;
    esac

    # Configure resolution delegation if absent.
    if [[ -z "$redirect" ]]; then
        arkhe sol-minter shoulder redirect \
            "$shoulder_id" "$expected_redirect" ||
            fail "$shoulder: resolution delegation failed"

        pass "$shoulder: resolution delegation configured"
    else
        pass "$shoulder: resolution delegation already configured"
    fi
}

verify_delegation() {
    local shoulder="$1"
    local record
    local expected_redirect

    expected_redirect="303 ${TERRA_RESOLVER}/ark:\$id"

    record="$(delegation_record "$shoulder")" ||
        fail "Could not inspect delegation for $shoulder"

    [[ -n "$record" ]] ||
        fail "$shoulder: delegation not advertised"

    jq -e -s \
        --arg shoulder "${NAAN}${shoulder}" \
        --arg minter "$TERRA_MINTER" \
        --arg redirect "$expected_redirect" '
            length == 1 and
            (.[0] |
                .shoulder == $shoulder and
                .status == "delegated" and
                .minter == $minter and
                .redirect == $redirect)
        ' <<< "$record" >/dev/null ||
        fail "$shoulder: delegation verification failed"

    pass "$shoulder: advertised delegation verified"
}

echo "======================================"
echo "ARKHE FEDERATION SETUP"
echo "======================================"

command -v docker >/dev/null ||
    fail "Docker is not installed"

command -v curl >/dev/null ||
    fail "curl is required"

command -v jq >/dev/null ||
    fail "jq is required"

[[ -f "$ROOT/.env" ]] ||
    fail "Missing .env file"

compose config --quiet ||
    fail "Invalid Compose configuration"

# Check both installations before making changes.
for service in sol-minter terra-minter; do
    compose exec -T "$service" arkhe --help \
        >/dev/null ||
        fail "$service is unavailable"
done

# 1. Register NAAN in both ledgers.
ensure_naan sol-minter
ensure_naan terra-minter

# 2. Establish original federation configuration.
ensure_shoulder sol-minter /s7 none
ensure_shoulder terra-minter /s7 "$ORG"
ensure_delegation /s7

# 3. Establish organisation-associated federation.
ensure_shoulder sol-minter /s8 "$ORG"
ensure_shoulder terra-minter /s8 "$ORG"
ensure_delegation /s8

# 4. Verify advertised delegation independently.
verify_delegation /s7
verify_delegation /s8

echo
echo "======================================"
echo "SETUP COMPLETE"
echo "======================================"
echo "NAAN:           $NAAN"
echo "Organisation:   $ORG"
echo "Commitment:     $COMMITMENT"
echo "Shoulders:      /s7 /s8"
echo "Sol resolver:   $SOL_RESOLVER"
echo "Terra minter:   $TERRA_MINTER"
echo "Terra resolver: $TERRA_RESOLVER"
echo
echo "Next: configure minting clients"
echo "and execute federation tests"

echo
echo "======================================"
echo "SETUP COMPLETE"
echo "======================================"
echo "NAAN:           $NAAN"
echo "Organisation:   $ORG"
echo "Commitment:     $COMMITMENT"
echo "Shoulders:      /s7 /s8"
echo "Sol resolver:   $SOL_RESOLVER"
echo "Terra minter:   $TERRA_MINTER"
echo "Terra resolver: $TERRA_RESOLVER"
echo
echo "Next: configure minting clients"
echo "and execute federation tests"
