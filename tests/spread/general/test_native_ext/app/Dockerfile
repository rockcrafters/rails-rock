FROM ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 AS build
WORKDIR /app
COPY Gemfile check.rb ./
RUN BUNDLE_FROZEN=0 bundle lock && bundle install

FROM ghcr.io/rockcrafters/rails-rock/rails:7.2-26.04
COPY --from=build --chown=584792:584792 /app /app
