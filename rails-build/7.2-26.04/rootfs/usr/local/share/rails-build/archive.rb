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
