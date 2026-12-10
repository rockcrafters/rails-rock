#!/usr/bin/env bash
# gems with c extensions, some forced to build from source, compile in
# rails-build and load in rails, whose ruby and libraries are the same debs.

source common.sh

name=test_native_ext
build_app "$name" app
trap 'docker image rm --force "$name" &>/dev/null || true' EXIT

docker run --rm --workdir /app --entrypoint /usr/bin/bundle "$name" \
    exec ruby check.rb | grep -Fxq ok
