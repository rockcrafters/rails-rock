#!/usr/bin/env bash
# the example rails app builds on rails-build, prepares its sqlite database on
# start in rails, and serves a page that writes to it and reads it back.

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

# the database is prepared once, a restart keeps the note.
docker restart "$name" > /dev/null
ip=$(docker inspect "$name" --format '{{.NetworkSettings.Networks.bridge.IPAddress}}')
wait_http "http://$ip:3000/up"
curl -fsS "http://$ip:3000/notes.json" | grep -Fq '"spread-note"'
