#!/usr/bin/env bash
# an app locked to a rails the archive does not have brings its own: bundler
# installs it into the app, next to the archive's rails in the rock.

source common.sh

name=test_byor
build_app "$name" "$SPREAD_PATH/examples/byor"
ip=$(launch "$name" "$name")
trap 'remove "$name"' EXIT

wait_http "http://$ip:3000/up"
curl -fsS "http://$ip:3000/" | grep -Fq '<h1>notes</h1>'

docker run --rm --workdir /app --entrypoint /usr/bin/bundle "$name" \
    exec ruby -e 'puts Gem.loaded_specs.fetch("rails").full_gem_path' \
    | grep -q '^/app/vendor/gems/gems/rails-8\.'
