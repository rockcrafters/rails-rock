require "bcrypt"
require "bootsnap"
require "msgpack"
require "nio4r"
require "pg"
require "psych"
require "puma"
require "sqlite3"

raise "bcrypt" unless BCrypt::Password.new(BCrypt::Password.create("x")) == "x"
raise "msgpack" unless MessagePack.unpack(MessagePack.pack([1, "a"])) == [1, "a"]
raise "psych" unless Psych.load("a: 1") == { "a" => 1 } && Psych::LIBYAML_VERSION.start_with?("0.2")
raise "pg" unless PG.library_version > 0
raise "sqlite3" unless SQLite3::Database.new(":memory:").execute("select 1 + 1") == [[2]]
raise "nio4r" unless NIO::Selector.new.empty?
puts "ok"
