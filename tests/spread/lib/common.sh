# Set bash options
set -eux

# build_app <tag> <dir> -- builds a rails app on the two rocks under test.
function build_app() {
    docker build \
        --build-arg "BUILD=$RAILS_BUILD_IMAGE:latest" \
        --build-arg "BASE=$RAILS_IMAGE:latest" \
        --tag "$1" "$2"
}

# launch <name> <image> [docker run args...] -- prints the container's bridge
# ip. the tests share the host's docker daemon, so the app is a sibling
# container and is reached by that ip, not through a published port.
function launch() {
    local name="$1" image="$2"
    shift 2
    docker rm -f "$name" &>/dev/null || true
    docker run -d --name "$name" \
        -e SECRET_KEY_BASE="$(head -c 64 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
        "$@" "$image" > /dev/null
    docker inspect "$name" --format '{{.NetworkSettings.Networks.bridge.IPAddress}}'
}

# the app logs through pebble, so `docker logs` only has pebble's own lines.
function remove() {
    docker exec "$1" pebble logs -n 50 2>&1 || docker logs "$1" 2>&1 | tail -50 || true
    docker rm --force "$1" &>/dev/null || true
}

function wait_http() {
    local url="$1" tries="${2:-90}" i
    for ((i = 0; i < tries; i++)); do
        if curl -fsS -o /dev/null "$url"; then
            return 0
        fi
        sleep 1
    done
    printf 'timed out waiting for %s\n' "$url" >&2
    return 1
}
