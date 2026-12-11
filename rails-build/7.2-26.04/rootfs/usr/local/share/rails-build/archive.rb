# rails new template that ~/.railsrc applies in the rails-build rock, so a new
# app resolves against the ubuntu archive's gems only. `rails new --no-rc`
# skips it.

# the debug gem is not in the archive, and no rails new flag leaves it out
gsub_file "Gemfile", /^ *# See .*\n *gem "debug".*\n/, ""
gsub_file "Gemfile", /^\n?group :development, :test do\n\s*end\n/, ""

# force_ssl stays, but the rock's pebble check reaches /up over plain http
production = File.join(destination_root, "config/environments/production.rb")
if File.exist?(production)
  uncomment_lines production, /config\.ssl_options = .*"\/up"/
end

database = File.join(destination_root, "config/database.yml")
if File.exist?(database)
  gsub_file database, "# database: path/to/persistent/storage/production.sqlite3",
    "database: storage/production.sqlite3"
end

# the ruby platform keeps the lock portable across architectures and picks the
# archive's native gems over rubygems.org's precompiled ones
run "bundle lock --local", abort_on_failure: true,
  env: { "BUNDLE_FROZEN" => "0", "BUNDLE_FORCE_RUBY_PLATFORM" => "1" }

# build on the rocks. --local keeps bundle install off rubygems.org, drop it to
# fetch gems the archive does not have
create_file "Dockerfile", <<~DOCKERFILE
  FROM ghcr.io/rockcrafters/rails-rock/rails-build:7.2-26.04 AS build
  WORKDIR /app
  COPY Gemfile Gemfile.lock ./
  RUN bundle install --local
  COPY . .
  RUN bin/rails assets:precompile

  FROM ghcr.io/rockcrafters/rails-rock/rails:7.2-26.04
  COPY --from=build --chown=584792:584792 /app /app
DOCKERFILE

create_file ".dockerignore", <<~DOCKERIGNORE
  /.git
  /.bundle
  /config/master.key
  /log/*
  /storage/*
  /tmp/*
  /vendor/bundle
  /vendor/gems
DOCKERIGNORE

# where bundler installs the gems the archive does not have
append_to_file ".gitignore", "/vendor/gems\n"
