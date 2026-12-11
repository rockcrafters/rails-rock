#!/usr/bin/env bash

source common.sh

name=test_rails_new
new_app app model Note body:string
grep -Fxq '  ruby' app/Gemfile.lock
build_app "$name" app --network=none

ip=$(launch "$name" "$name")
trap 'remove "$name"' EXIT
wait_http "http://$ip:3000/up"
[ "$(curl -s -o /dev/null -w '%{http_code}' "http://$ip:3000/up")" = 200 ]

# the database is prepared on start, as _daemon_ can write it, and a restart
# keeps it
runner() { docker exec "$name" pebble exec --context rails -- /app/bin/rails runner "$1"; }
runner 'Note.create!(body: "spread-note")'
docker restart "$name" > /dev/null
ip=$(docker inspect "$name" --format '{{.NetworkSettings.Networks.bridge.IPAddress}}')
wait_http "http://$ip:3000/up"
runner 'puts Note.pluck(:body)' | grep -Fxq spread-note

# nothing is bundled into the app, every gem comes from the rock
paths=$(docker run --rm --workdir /app --entrypoint /usr/bin/ruby "$name" \
    -rbundler/setup -e 'puts Bundler.load.specs.map(&:full_gem_path)')
grep -q '/rails-7\.2\.' <<< "$paths"
if grep '^/app/' <<< "$paths"; then
    exit 1
fi
