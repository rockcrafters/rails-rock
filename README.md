# rails rock

[![CI](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml/badge.svg)](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![rocks](https://img.shields.io/badge/%F0%9F%AA%A8-rocks-E95420)](https://documentation.ubuntu.com/rockcraft/)
[![ghcr rails](https://img.shields.io/badge/ghcr-rails-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails)
[![ghcr rails-build](https://img.shields.io/badge/ghcr-rails--build-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails-build)

two chiselled [rocks](https://documentation.ubuntu.com/rockcraft/) for shipping a [ruby on rails](https://rubyonrails.org/) app in a multi-stage Dockerfile:

- `rails-build` -- everything in `rails`, plus the `rails`, `rake` and `puma` commands, gcc, make, pkg-config, git, apt-get, and headers for ruby, libpq, libyaml, openssl and zlib. this is where `bundle install` and `assets:precompile` run.
- `rails` -- ruby 3.3, rubygems, bundler, and rails 7.2 with puma, sqlite3, pg, bootsnap, propshaft, jbuilder and stimulus-rails, along with their runtime libraries (libpq, sqlite, libxml2, jemalloc, libyaml, openssl and tzdata). no shell and no compiler. runs the app in `/app` as `_daemon_`.

both rocks are built from ubuntu 26.04 debs, including rails and its gems, so native extensions compiled in `rails-build` work in `rails`. apps locked to the archive's rails version use the gems already in the rock. apps locked to another version bundle their own (see [which rails](#which-rails)).

```dockerfile
FROM ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 AS build
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
RUN bin/rails assets:precompile

FROM ghcr.io/rockcrafters/rails-rock/rails:7.2-26.04
COPY --from=build --chown=584792:584792 /app /app
```

```shell
docker build -t my-app .
docker run -d -p 3000:3000 -e SECRET_KEY_BASE my-app
curl -fsS http://localhost:3000/up
```

the image carries no secrets. pass `SECRET_KEY_BASE` (or `RAILS_MASTER_KEY`) at runtime from your deployment environment. a standard rails app does not need either during `assets:precompile`. if your initializers read a secret at build time, pass it as a build secret instead of a build arg, `ENV` or dummy value so it stays out of the image layers:

```dockerfile
RUN --mount=type=secret,id=SECRET_KEY_BASE,env=SECRET_KEY_BASE bin/rails assets:precompile
```

```shell
docker build --secret id=SECRET_KEY_BASE -t my-app .
```

see [examples/hello](examples/hello) for a complete app using the archive's rails, and [examples/byor](examples/byor) for the same app on rails 8.1.

## which rails

bundler reuses any installed gem whose version matches `Gemfile.lock` and installs the rest into `vendor/gems`, so the lockfile decides which rails you run:

- **the archive's rails** -- lock to rails 7.2.3 and the other gems in the rock. the app only bundles what the archive does not include, and the rest gets ubuntu security updates through the rock.
- **your own rails** -- lock to any other version (e.g. rails 8) and the app bundles rails itself. the archive's copy stays unused in the rock.

to create a new app using the archive's rails:

```shell
docker run --rm -v "$PWD:/src" -w /src -e BUNDLE_FROZEN=0 -e BUNDLE_FORCE_RUBY_PLATFORM=1 \
    --entrypoint /usr/bin/bash ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 -c \
    'rails new my-app --skip-bundle --asset-pipeline=propshaft && cd my-app && bundle install --prefer-local'
```

- `--prefer-local` tells bundler to pick installed gems over newer ones on rubygems.org.
- `BUNDLE_FORCE_RUBY_PLATFORM` locks to the `ruby` platform so the archive's native gems (nokogiri, sqlite3, pg, puma, ...) are used instead of precompiled ones from rubygems.org.
- `--asset-pipeline=propshaft` is needed because sprockets-rails is not in the archive. importmap-rails and turbo-rails are not in the archive either, so they get bundled into the app unless you pass `--minimal`.
- the generated `config/database.yml` does not set a production sqlite path, so point it at `storage/` like [examples/hello](examples/hello) does.

to migrate an existing app, pin `gem "rails", "~> 7.2.3"`, remove `Gemfile.lock`, and run the same `docker run` command from the app directory with just `bundle install --prefer-local` after `-c`. `BUNDLE_FROZEN=0` allows bundler to write the new lockfile.

## running

the `rails` service runs `/usr/local/bin/rails-serve` in place of the `bin/docker-entrypoint` that rails generates. if `config/database.yml` exists, it runs `bin/rails db:prepare`, then starts `bin/rails server` on `0.0.0.0:3000`. the pebble `up` check polls `/up`.

env | default | effect
---|---|---
`RAILS_ENV` | `production` |
`PORT` | `3000` | read by the `config/puma.rb` rails generates
`RAILS_DB_PREPARE` | | `false` skips `db:prepare`
`BINDING` | `0.0.0.0` | address the server listens on
`LD_PRELOAD` | `/usr/local/lib/libjemalloc.so` | empty to run without jemalloc

`COPY --chown` gives the app files to `_daemon_` (uid 584792) so it can write to `tmp/`, `log/` and `storage/`. mount a volume at `/app/storage` to persist a sqlite database.

because the rock has no shell, run one-off commands through pebble or by invoking the program directly:

```shell
docker exec my-app pebble exec --context rails -- /app/bin/rails runner 'p Note.count'
docker run --rm --workdir /app --entrypoint /usr/bin/bundle my-app exec rails --version
```

## building

both rocks set `BUNDLE_FROZEN=1`, `BUNDLE_WITHOUT=development:test`, and `BUNDLE_VERSION=system` (so bundler uses the version in the rock rather than the one in `Gemfile.lock`). `GEM_HOME=/app/vendor/gems` puts app-specific gems inside `/app`, while `GEM_PATH` keeps the archive's gems on the lookup path after them.

if a gem needs a library that `rails-build` does not include, install its `-dev` package with `apt-get` in the build stage. the runtime library still has to be in the `rails` rock, which currently includes libpq, sqlite, libxml2, libxslt, libyaml, openssl and zlib. gems needing other libraries, such as mysql2 (libmariadb) or image_processing (libvips), are not supported yet.

## developing

```shell
make build   # needs linux and rockcraft
make test    # needs docker and spread, using the rocks from make build
```

tests are [spread](https://github.com/canonical/spread) tasks under `tests/spread/` using the [spread-bread](https://github.com/lczyk/spread-bread) docker backend. they build sample apps on the two rocks and run them as sibling containers.

some packages do not have slice definitions in [chisel-releases](https://github.com/canonical/chisel-releases) yet. those live in each rock's `slices/` directory and are overlaid onto the release before cutting. the build fails as soon as a local slice file matches upstream, so we know to remove it.

pushing an `r<N>` tag builds, tests and publishes both rocks to ghcr together.
