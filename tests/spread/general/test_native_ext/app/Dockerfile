ARG BUILD
ARG BASE

FROM ${BUILD} AS build
WORKDIR /app
COPY Gemfile check.rb ./
RUN BUNDLE_DEPLOYMENT=0 bundle lock && bundle install

FROM ${BASE}
COPY --from=build --chown=584792:584792 /app /app
