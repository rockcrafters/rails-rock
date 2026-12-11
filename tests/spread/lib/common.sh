set -eux

# new_app <dir> [rails generate args...] -- rails new in rails-build, with its
# archive defaults and no network, copied out to <dir>
function new_app() {
    local dir="$1" tag
    shift
    tag="new-app-$(basename "$dir")-$$"
    local generate=":"
    if [ $# -gt 0 ]; then
        generate="RAILS_ENV=development bin/rails generate $*"
    fi
    docker build --network=none --tag "$tag" - <<EOF
FROM $RAILS_BUILD_IMAGE:latest
WORKDIR /src
RUN rails new app && cd app && $generate
EOF
    rm -rf "${dir:?}"
    docker create --name "$tag" "$tag" > /dev/null
    docker cp "$tag:/src/app" "$dir"
    docker rm "$tag" > /dev/null
    docker image rm "$tag" > /dev/null
}

# build_app <tag> <dir> [docker build args...]. the Dockerfiles name the
# published rocks, so point them at the ones under test
function build_app() {
    local tag="$1" dir="$2"
    shift 2
    sed -e "s|ghcr.io/rockcrafters/rails-rock/rails-build:[^ ]*|$RAILS_BUILD_IMAGE:latest|" \
        -e "s|ghcr.io/rockcrafters/rails-rock/rails:[^ ]*|$RAILS_IMAGE:latest|" \
        "$dir/Dockerfile" | docker build -f - "$@" --tag "$tag" "$dir"
}

# prints the bridge ip, how sibling containers reach the app
function launch() {
    local name="$1" image="$2"
    shift 2
    docker rm -f "$name" &>/dev/null || true
    docker run -d --name "$name" \
        -e SECRET_KEY_BASE="$(head -c 64 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
        "$@" "$image" > /dev/null
    docker inspect "$name" --format '{{.NetworkSettings.Networks.bridge.IPAddress}}'
}

# app output goes through pebble, so docker logs only shows pebble itself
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
