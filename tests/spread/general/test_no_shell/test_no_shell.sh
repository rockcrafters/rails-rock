#!/usr/bin/env bash
# rails carries a ruby runtime and nothing to build or script with.

source common.sh

run() { docker run --rm --entrypoint "$@"; }

run /usr/bin/ruby "$RAILS_IMAGE" -e 'puts RUBY_VERSION' | grep -q '^3\.3\.'
run /usr/bin/bundle "$RAILS_IMAGE" --version | grep -Fq 'Bundler version'

for missing in /bin/sh /usr/bin/bash /usr/bin/gcc /usr/bin/make /usr/bin/apt-get; do
    ! run "$missing" "$RAILS_IMAGE" --version &>/dev/null
done
