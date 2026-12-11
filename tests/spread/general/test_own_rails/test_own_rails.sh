#!/usr/bin/env bash

source common.sh

name=test_own_rails
new_app app
sed -i 's/^gem "rails", .*/gem "rails", "~> 8.1.0"/' app/Gemfile

# lock against rubygems.org, as an app on a rails the archive lacks does
docker build --tag "$name-lock" -f - app <<EOF
FROM $RAILS_BUILD_IMAGE:latest
WORKDIR /src
COPY Gemfile ./
RUN BUNDLE_FROZEN=0 bundle lock
EOF
docker create --name "$name-lock" "$name-lock" > /dev/null
trap 'docker rm -f "$name-lock" &>/dev/null || true' EXIT
docker cp "$name-lock:/src/Gemfile.lock" app/Gemfile.lock

# opting in to rubygems.org is dropping --local
sed -i 's/^RUN bundle install --local$/RUN bundle install/' app/Dockerfile
grep -Fxq 'RUN bundle install' app/Dockerfile
build_app "$name" app

ip=$(launch "$name" "$name")
trap 'remove "$name"; docker rm -f "$name-lock" &>/dev/null || true' EXIT
wait_http "http://$ip:3000/up"

docker run --rm --workdir /app --entrypoint /usr/bin/ruby "$name" \
    -rbundler/setup -e 'puts Gem.loaded_specs.fetch("rails").full_gem_path' \
    | grep -q '^/app/vendor/gems/gems/rails-8\.1\.'
