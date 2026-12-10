#!/usr/bin/env bash
# a build that needs a library the rock does not carry can apt-get it.

source common.sh

docker run --rm --entrypoint /usr/bin/bash "$RAILS_BUILD_IMAGE" -exc '
    apt-get update
    apt-get install -y --no-install-recommends libsqlite3-dev
    pkg-config --exists sqlite3
'
