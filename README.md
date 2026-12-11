# rails rock

[![CI](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml/badge.svg)](https://github.com/rockcrafters/rails-rock/actions/workflows/ci.yaml)
[![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![rocks](https://img.shields.io/badge/%F0%9F%AA%A8-rocks-E95420)](https://documentation.ubuntu.com/rockcraft/)

[![ghcr rails](https://img.shields.io/badge/ghcr-rails-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails)
[![ghcr rails-build](https://img.shields.io/badge/ghcr-rails--build-blue?logo=docker)](https://github.com/rockcrafters/rails-rock/pkgs/container/rails-rock%2Frails-build)

hardened [ruby on rails](https://rubyonrails.org/) [rocks](https://documentation.ubuntu.com/rockcraft/) for building and deploying a rails app.

- `rails` -- ruby 3.3 and rails 7.2 with puma, sqlite3, pg, bootsnap, *propshaft* and jbuilder. runs the app in `/app`.
- `rails-build` -- `rails` + C toolchain, make, pkg-config, git, apt, and headers for ruby, and included libs. run your `bundle install` and `assets:precompile` here.

this is an example of how you could use these rocks:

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

## the trolley problem

when building ruby the lockfile of your app decides which gems to run. any gems which match the ones already installed will be used, and the rest will be installed into `vendor/gems`. if you want to use rails from this rock, your lockfile must lock to rails matching the version in the rock.

to migrate an existing app, pin `gem "rails", "~> 7.2.3"`, remove `Gemfile.lock`, and lock it against the rock from the app directory:

```shell
docker run --rm -v "$PWD:/src" -w /src -e BUNDLE_FROZEN=0 -e BUNDLE_FORCE_RUBY_PLATFORM=1 \
    --entrypoint /usr/bin/bundle ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 lock --local
```

it names any gem the archive does not have. drop or replace those, or opt in to fetching them by dropping `--local`.

--- 

`rails new` in `rails-build` reads its defaults from `/root/.railsrc`. The default config sets up the app to only use what's included in the rock.

- `--asset-pipeline=propshaft` since sprockets-rails is not in the archive.
- `--skip-javascript` since importmap-rails and turbo-rails are not in the archive.
- `--skip-active-storage`, so `assets:precompile` needs no secret. this also skips action text and action mailbox.
- `--skip-system-test`, `--skip-dev-gems`, `--skip-brakeman` and `--skip-rubocop` for the development and test gems the archive or the rock lacks.
- `--skip-docker`, since the template writes a Dockerfile for the rocks instead, with a `.dockerignore`, and adds `/vendor/gems` to `.gitignore`.
- a template that drops the `debug` gem, exempts `/up` from `force_ssl`'s https redirect so the pebble check reaches it, sets the production sqlite path under `storage/`, and runs `bundle lock --local` for the `ruby` platform, so the lock is portable across architectures and picks the archive's native gems.

## developing

```shell
make build   # needs linux and rockcraft
make test    # needs docker, spread and ssh-keyscan, using the rocks from make build
```

tests are [spread](https://github.com/canonical/spread) tasks under `tests/spread/`. spread runs them in a [spread-bread](https://github.com/lczyk/spread-bread) `bread-docker` container with the host's docker socket mounted, so every app they build and run is a sibling container on the host. the backend is inline in `spread.yaml`. the tests make their apps with `rails new` in `rails-build`, so no sample apps are committed.

some packages do not have slice definitions in [chisel-releases](https://github.com/canonical/chisel-releases) yet. those live in each rock's `slices/` directory and are overlaid onto the release before cutting. the build fails as soon as a local slice file matches upstream, so we know to remove it.

pushing an `r<N>` tag builds, tests and publishes both rocks to ghcr together.
