# rails rock

[![CI](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml/badge.svg)](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![rocks](https://img.shields.io/badge/%F0%9F%AA%A8-rocks-E95420)](https://documentation.ubuntu.com/rockcraft/)
[![ghcr rails](https://img.shields.io/badge/ghcr-rails-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails)
[![ghcr rails-build](https://img.shields.io/badge/ghcr-rails--build-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails-build)

two chiselled [rocks](https://documentation.ubuntu.com/rockcraft/) for shipping a [ruby on rails](https://rubyonrails.org/) app in a multi-stage Dockerfile:

- `rails-build` -- everything in `rails`, plus the `rails`, `rake` and `puma` commands, gcc, make, pkg-config, git, apt-get, and headers for ruby, libpq, libyaml, openssl and zlib. this is where `bundle install` and `assets:precompile` run.
- `rails` -- ruby 3.3, rubygems, bundler, and rails 7.2 with puma, sqlite3, pg, bootsnap, propshaft and jbuilder, along with their runtime libraries (libpq, sqlite, libxml2, jemalloc, libyaml, openssl and tzdata). no shell and no compiler. runs the app in `/app` as `_daemon_`.

both rocks are built from ubuntu 26.04 debs, including rails and its gems, so native extensions compiled in `rails-build` work in `rails`. apps locked to the archive's rails version use the gems already in the rock. apps locked to another version bundle their own (see [which rails](#which-rails)).

```dockerfile
FROM ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 AS build
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install --local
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

the image carries no secrets. pass `SECRET_KEY_BASE` (or `RAILS_MASTER_KEY`) at runtime from your deployment environment. an app made with the defaults below needs neither during `assets:precompile`. rails 7.2's active storage reads the secret at boot, so an app that uses it, or whose own initializers read one, has to get it at build time. pass it as a build secret instead of a build arg, `ENV` or dummy value so it stays out of the image layers:

```dockerfile
RUN --mount=type=secret,id=SECRET_KEY_BASE,env=SECRET_KEY_BASE bin/rails assets:precompile
```

```shell
docker build --secret id=SECRET_KEY_BASE -t my-app .
```

see [examples/hello](examples/hello) for a complete app using the archive's rails, and [examples/byor](examples/byor) for the same app on rails 8.1.

## which rails

bundler reuses any installed gem whose version matches `Gemfile.lock` and installs the rest into `vendor/gems`, so the lockfile decides which rails you run:

- **the archive's rails** -- lock to rails 7.2.3 and the other gems in the rock. every gem comes from the ubuntu archive and gets its security updates through the rock.
- **your own rails** -- lock to any other version (e.g. rails 8) and the app bundles rails itself from rubygems.org. the archive's copy stays unused in the rock.

the archive's rails is the default. `bundle install --local` in the Dockerfile never reaches rubygems.org and fails, naming the gems, if the lock needs one the rock lacks. drop `--local` to opt in to fetching them, as [examples/byor](examples/byor) does.

to create a new app using the archive's rails:

```shell
docker run --rm -v "$PWD:/src" -w /src --entrypoint /usr/bin/rails \
    ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 new my-app
```

`rails new` in `rails-build` reads its defaults from `/root/.railsrc`, so the app needs nothing the archive does not have, and it locks without the network:

- `--asset-pipeline=propshaft` since sprockets-rails is not in the archive.
- `--skip-javascript` since importmap-rails and turbo-rails are not in the archive either.
- `--skip-active-storage`, so `assets:precompile` needs no secret. this also skips action text and action mailbox.
- `--skip-system-test`, `--skip-dev-gems`, `--skip-brakeman` and `--skip-rubocop` for the development and test gems the archive or the rock lacks.
- a template that drops the `debug` gem, exempts `/up` from `force_ssl`'s https redirect so the pebble check reaches it, sets the production sqlite path under `storage/`, and runs `bundle lock --local` for the `ruby` platform, so the lock is portable across architectures and picks the archive's native gems.

flags on the command line win over the rc file, e.g. `rails new my-app --no-skip-active-storage`. `rails new --no-rc` gives stock rails, with gems from rubygems.org.

to migrate an existing app, pin `gem "rails", "~> 7.2.3"`, remove `Gemfile.lock`, and lock it against the rock from the app directory:

```shell
docker run --rm -v "$PWD:/src" -w /src -e BUNDLE_FROZEN=0 -e BUNDLE_FORCE_RUBY_PLATFORM=1 \
    --entrypoint /usr/bin/bundle ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 lock --local
```

it names any gem the archive does not have. drop or replace those, or opt in to fetching them as above.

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
