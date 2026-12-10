#!/usr/bin/env bash
# rails-build compiles and links c against ruby and the libraries rails gems
# use, finds them through the pkg-config name mkmf calls, and runs the tools
# bundler shells out to.

source common.sh

docker run --rm --workdir /root --entrypoint /usr/bin/bash "$RAILS_BUILD_IMAGE" -exc '
    gem --version
    bundle --version
    git --version
    make --version | grep -Fq "GNU Make"
    pkgconfig="$(ruby -e "print RbConfig::CONFIG[%q(PKG_CONFIG)]")"
    "$pkgconfig" --exists libpq yaml-0.1 openssl ruby-3.3

    cat > hello.c <<"C"
#include <ruby.h>
#include <yaml.h>
#include <libpq-fe.h>
#include <openssl/ssl.h>
#include <zlib.h>
#include <math.h>
int main(void) { return !(PQlibVersion() > 0 && zlibVersion() && OPENSSL_VERSION_NUMBER && sqrt(4) == 2); }
C
    cc hello.c $("$pkgconfig" --cflags --libs ruby-3.3 yaml-0.1 libpq openssl) -lz -lm -o hello
    ./hello
'
