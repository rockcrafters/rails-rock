#!/usr/bin/env bash

source common.sh

name=test_native_ext
build_app "$name" app
trap 'docker image rm --force "$name" &>/dev/null || true' EXIT

docker run --rm --workdir /app --entrypoint /usr/bin/ruby "$name" \
    -rbundler/setup check.rb | grep -Fxq ok
