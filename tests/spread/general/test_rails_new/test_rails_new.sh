#!/usr/bin/env bash

source common.sh

name=test_rails_new
docker build --network=none --tag "$name-new" - <<EOF
FROM $RAILS_BUILD_IMAGE:latest
WORKDIR /src
RUN rails new my-app
EOF

rm -rf app
docker create --name "$name-new" "$name-new" > /dev/null
trap 'docker rm -f "$name-new" &>/dev/null || true' EXIT
docker cp "$name-new:/src/my-app" app
grep -Fxq '  ruby' app/Gemfile.lock

cp "$SPREAD_PATH/examples/hello/Dockerfile" "$SPREAD_PATH/examples/hello/.dockerignore" app/
docker build --network=none \
    --build-arg "BUILD=$RAILS_BUILD_IMAGE:latest" \
    --build-arg "BASE=$RAILS_IMAGE:latest" \
    --tag "$name" app

ip=$(launch "$name" "$name")
trap 'remove "$name"; docker rm -f "$name-new" &>/dev/null || true' EXIT
wait_http "http://$ip:3000/up"
[ "$(curl -s -o /dev/null -w '%{http_code}' "http://$ip:3000/up")" = 200 ]

# nothing is bundled into the app, every gem comes from the rock
paths=$(docker run --rm --workdir /app --entrypoint /usr/bin/ruby "$name" \
    -rbundler/setup -e 'puts Bundler.load.specs.map(&:full_gem_path)')
grep -q '/rails-7\.2\.' <<< "$paths"
if grep '^/app/' <<< "$paths"; then
    exit 1
fi
