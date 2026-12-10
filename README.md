# rails rock

[![CI](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml/badge.svg)](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![rocks](https://img.shields.io/badge/%F0%9F%AA%A8-rocks-E95420)](https://documentation.ubuntu.com/rockcraft/)
[![ghcr rails](https://img.shields.io/badge/ghcr-rails-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails)
[![ghcr rails-build](https://img.shields.io/badge/ghcr-rails--build-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails-build)

two chiselled [rocks](https://documentation.ubuntu.com/rockcraft/) to ship a [ruby on rails](https://rubyonrails.org/) app in a container, as the two stages of its Dockerfile:

- `rails-build` -- everything in `rails`, plus the `rails`, `rake` and `puma` commands, ruby's headers, gcc, make, pkg-config, git, apt-get, and the headers of libpq, libyaml, openssl and zlib. `bundle install` and `assets:precompile` run here.
- `rails` -- ruby 3.3, rubygems, bundler, rails 7.2 with puma, sqlite3, pg, bootsnap, propshaft, jbuilder and stimulus-rails, and the libraries they load: libpq, sqlite, libxml2, jemalloc, libyaml, openssl, the timezone data. no shell, no compiler. runs the app in `/app` as `_daemon_`.

both come from the ubuntu 26.04 debs, rails and its gems included, so gems compiled in one load in the other. an app locked to the archive's rails uses it from the rock. one locked to any other rails brings its own (see [which rails](#which-rails)).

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

the image carries no secrets: `SECRET_KEY_BASE` (or `RAILS_MASTER_KEY`) comes from the environment at run time, from wherever the deployment keeps its secrets. `assets:precompile` needs none for an app rails generates. if an app's initializers read one at build time, hand it over as a build secret, which stays out of the image's layers, rather than as a build arg, an `ENV` or a dummy value:

```dockerfile
RUN --mount=type=secret,id=SECRET_KEY_BASE,env=SECRET_KEY_BASE bin/rails assets:precompile
```

```shell
docker build --secret id=SECRET_KEY_BASE -t my-app .
```

[examples/hello](examples/hello) is a whole app built this way, on the archive's rails. [examples/byor](examples/byor) is the same app on rails 8.1.

## which rails

bundler uses an installed gem when it is the exact version the `Gemfile.lock` names, and installs the rest into the app's `vendor/gems`. so the lockfile decides:

- **the archive's rails** -- locked to rails 7.2.3 and the other gems the rocks carry, the app bundles only what the archive lacks. those gems get ubuntu's security updates through the rock.
- **your own rails** -- locked to any other version, e.g. a rails 8 app, the app bundles all of rails itself. the archive's copy sits unused in the rock.

a new app starts on the archive's rails from the build rock:

```shell
docker run --rm -v "$PWD:/src" -w /src -e BUNDLE_FROZEN=0 -e BUNDLE_FORCE_RUBY_PLATFORM=1 \
    --entrypoint /usr/bin/bash ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 -c \
    'rails new my-app --skip-bundle --asset-pipeline=propshaft && cd my-app && bundle install --prefer-local'
```

- `--prefer-local` makes the resolve take installed gems over newer ones from rubygems.org.
- `BUNDLE_FORCE_RUBY_PLATFORM` locks the `ruby` platform only, so the archive's native gems (nokogiri, sqlite3, pg, puma, ...) win over the precompiled ones on rubygems.org.
- the archive has no sprockets-rails, so `--asset-pipeline=propshaft`. importmap-rails and turbo-rails are not in the archive either and get bundled into the app. `--minimal` leaves them out.
- the generated `config/database.yml` has no production path for sqlite. set one under `storage/`, as [examples/hello](examples/hello) does.

an existing app moves over the same way: pin `gem "rails", "~> 7.2.3"`, drop its `Gemfile.lock`, and run the same `docker run` from the app's directory with only `bundle install --prefer-local` after `-c`. the `BUNDLE_FROZEN=0` there is what lets bundler write a new lockfile.

## running

the `rails` service runs `/usr/local/bin/rails-serve`, which stands in for the `bin/docker-entrypoint` rails generates: if the app has a `config/database.yml` it runs `bin/rails db:prepare`, then it starts `bin/rails server` on `0.0.0.0:3000`. the pebble check `up` polls `/up`.

env | default | effect
---|---|---
`RAILS_ENV` | `production` |
`PORT` | `3000` | read by the `config/puma.rb` rails generates
`RAILS_DB_PREPARE` | | `false` skips `db:prepare`
`BINDING` | `0.0.0.0` | address the server listens on
`LD_PRELOAD` | `/usr/local/lib/libjemalloc.so` | empty to run without jemalloc

the app's files belong to `_daemon_` (uid 584792) with `COPY --chown`, so it can write to `tmp/`, `log/` and `storage/`. mount a volume over `/app/storage` to keep a sqlite database.

with no shell, a one-off command goes through pebble or names its program:

```shell
docker exec my-app pebble exec --context rails -- /app/bin/rails runner 'p Note.count'
docker run --rm --workdir /app --entrypoint /usr/bin/bundle my-app exec rails --version
```

## building

`bundle install` runs with `BUNDLE_FROZEN=1` and `BUNDLE_WITHOUT=development:test` already set in both rocks, and `BUNDLE_VERSION=system` keeps the bundler in the rock in place of the one the lockfile names. `GEM_HOME=/app/vendor/gems` puts what bundler installs inside the app, and `GEM_PATH` keeps the archive's gems after it.

a gem that needs a library the build rock lacks can `apt-get install` its `-dev` package in the build stage. the `rails` rock has to carry the runtime half of it too, which today means libpq, sqlite, libxml2, libxslt, libyaml, openssl and zlib. mysql2 (libmariadb) or image_processing (libvips) do not run there yet.

## developing

```shell
make build   # needs linux and rockcraft
make test    # needs docker and spread, against the rocks make build packed
```

the tests are [spread](https://github.com/canonical/spread) tasks under `tests/spread/` on the docker backend of [spread-bread](https://github.com/lczyk/spread-bread). they build apps on the two rocks and run them as sibling containers.

some packages the rocks need are not sliced in [chisel-releases](https://github.com/canonical/chisel-releases) yet. their slice definitions live in each rock's `slices/` and are laid over the release before the cut, until they land upstream. a build fails once a vendored file matches upstream as is, as a prompt to drop it.

releases are cut by pushing an `r<N>` tag, which builds, tests and publishes both rocks to ghcr together.
