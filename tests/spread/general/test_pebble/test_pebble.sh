#!/usr/bin/env bash
# pebble starts the rails service as _daemon_ and the up check reports ready.

source common.sh

name=test_pebble
build_app "$name" "$SPREAD_PATH/examples/hello"
ip=$(launch "$name" "$name")
trap 'remove "$name"' EXIT

wait_http "http://$ip:3000/up"

docker exec "$name" pebble services rails | grep -Eq '^rails +enabled +active'

for ((i = 0; i < 30; i++)); do
    if docker exec "$name" pebble health --level=ready &>/dev/null; then
        break
    fi
    sleep 1
done
docker exec "$name" pebble health --level=ready

docker exec "$name" pebble exec -- /usr/bin/ruby -e \
    'pid = Dir["/proc/[0-9]*"].find { |d| File.read("#{d}/cmdline").include?("puma") rescue false }; puts File.stat(pid).uid' \
    | grep -Fxq 584792
