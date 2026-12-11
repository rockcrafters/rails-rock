# syntax=docker/dockerfile:1

ARG BUILD=ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04
ARG BASE=ghcr.io/rockcrafters/rails-rock/rails:7.2-26.04

FROM ${BUILD} AS build
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install --local
COPY . .
RUN bin/rails assets:precompile

FROM ${BASE}
COPY --from=build --chown=584792:584792 /app /app
