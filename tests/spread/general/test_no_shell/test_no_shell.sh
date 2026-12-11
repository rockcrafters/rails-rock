#!/usr/bin/env bash

source common.sh

run() { docker run --rm --entrypoint "$@"; }

run /usr/bin/ruby "$RAILS_IMAGE" -e 'puts RUBY_VERSION' | grep -q '^3\.3\.'
run /usr/bin/ruby "$RAILS_IMAGE" -rbundler -e 'puts Bundler::VERSION' | grep -q '^2\.'

for missing in /bin/sh /usr/bin/bash /usr/bin/gcc /usr/bin/make /usr/bin/apt-get /usr/bin/bundle; do
    ! run "$missing" "$RAILS_IMAGE" --version &>/dev/null
done
