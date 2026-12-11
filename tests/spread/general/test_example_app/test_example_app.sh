#!/usr/bin/env bash

source common.sh

name=test_example_app
build_app "$name" "$SPREAD_PATH/examples/hello"
ip=$(launch "$name" "$name")
trap 'remove "$name"' EXIT

wait_http "http://$ip:3000/up"

curl -fsS "http://$ip:3000/" | grep -Fq '<h1>notes</h1>'

status=$(curl -s -o /dev/null -w '%{http_code}' -X POST -d body=spread-note "http://$ip:3000/notes")
[ "$status" = 303 ]
curl -fsS "http://$ip:3000/notes.json" | grep -Fq '"spread-note"'

docker restart "$name" > /dev/null
ip=$(docker inspect "$name" --format '{{.NetworkSettings.Networks.bridge.IPAddress}}')
wait_http "http://$ip:3000/up"
curl -fsS "http://$ip:3000/notes.json" | grep -Fq '"spread-note"'

docker run --rm --workdir /app --entrypoint /usr/bin/ruby "$name" \
    -rbundler/setup -e 'puts Gem.loaded_specs.fetch("rails").full_gem_path' \
    | grep -q '^/usr/share/rubygems-integration/all/gems/rails-7\.2\.'
