# syntax=docker/dockerfile:1

# BUILD and BASE default to the published rocks. the tests point them at the
# locally built ones.
ARG BUILD=ghcr.io/rockcrafters/rails-rock/rails-build:3.3-26.04
ARG BASE=ghcr.io/rockcrafters/rails-rock/rails:3.3-26.04

FROM ${BUILD} AS build
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
RUN SECRET_KEY_BASE_DUMMY=1 bin/rails assets:precompile

FROM ${BASE}
COPY --from=build --chown=584792:584792 /app /app
