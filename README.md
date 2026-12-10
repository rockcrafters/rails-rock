# rails rock

[![CI](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml/badge.svg)](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![rocks](https://img.shields.io/badge/%F0%9F%AA%A8-rocks-E95420)](https://documentation.ubuntu.com/rockcraft/)
[![ghcr rails](https://img.shields.io/badge/ghcr-rails-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails)
[![ghcr rails-build](https://img.shields.io/badge/ghcr-rails--build-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails-build)

two chiselled [rocks](https://documentation.ubuntu.com/rockcraft/) to ship a [ruby on rails](https://rubyonrails.org/) app in a container, as the two stages of its Dockerfile:

- `rails-build` -- ruby 3.3 with its headers, rubygems, bundler, gcc, make, pkg-config, git, apt-get, and the headers of libpq, libyaml, openssl and zlib. `bundle install` and `assets:precompile` run here.
- `rails` -- ruby 3.3, rubygems, bundler, and the libraries rails apps load at runtime: libpq, sqlite, jemalloc, libyaml, openssl, the timezone data. no shell, no compiler. runs the app in `/app` as `_daemon_`.

both come from the ubuntu 26.04 debs, so gems compiled in one load in the other. rails itself is not in either, it comes from the app's `Gemfile.lock`.

```dockerfile
FROM ghcr.io/rockcrafters/rails-rock/rails-build:3.3-26.04 AS build
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
RUN SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile

FROM ghcr.io/rockcrafters/rails-rock/rails:3.3-26.04
COPY --from=build --chown=584792:584792 /app /app
```

```shell
docker build -t my-app .
docker run -d -p 3000:3000 -e SECRET_KEY_BASE="$(openssl rand -hex 64)" my-app
curl -fsS http://localhost:3000/up
```

[examples/hello](examples/hello) is a whole app built this way.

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

`bundle install` runs with `BUNDLE_DEPLOYMENT=1`, `BUNDLE_PATH=/app/vendor/bundle` and `BUNDLE_WITHOUT=development:test` already set in both rocks, and `BUNDLE_VERSION=system` keeps the bundler in the rock in place of the one the lockfile names.

a gem that needs a library the build rock lacks can `apt-get install` its `-dev` package in the build stage. the `rails` rock has to carry the runtime half of it too, which today means libpq, sqlite, libyaml, openssl and zlib. mysql2 (libmariadb) or image_processing (libvips) do not run there yet.

## developing

```shell
make build   # needs linux and rockcraft
make test    # needs docker and spread, against the rocks make build packed
```

the tests are [spread](https://github.com/canonical/spread) tasks under `tests/spread/` on the docker backend of [spread-bread](https://github.com/lczyk/spread-bread). they build apps on the two rocks and run them as sibling containers.

some packages the rocks need are not sliced in [chisel-releases](https://github.com/canonical/chisel-releases) yet. their slice definitions live in each rock's `slices/` and are laid over the release before the cut, until they land upstream. a build fails once a vendored file matches upstream as is, as a prompt to drop it.

releases are cut by pushing an `r<N>` tag, which builds, tests and publishes both rocks to ghcr together.
