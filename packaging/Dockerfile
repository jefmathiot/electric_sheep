# syntax=docker/dockerfile:1
#
# Builds a self-contained Debian package of Electric Sheep IO for the
# distribution given by BASE_IMAGE. Ruby is compiled and embedded in
# /opt/electric_sheep so the package never depends on the system Ruby.
#
# Use packaging/build.sh rather than invoking this file directly.

ARG BASE_IMAGE=debian:bookworm

FROM ${BASE_IMAGE} AS ruby
ARG RUBY_VERSION=4.0.10
ARG RUBY_SHA256=b53eef3371fa5d3e3b74340edcd015f06d5d8853968d4e539a5264fce41ed9f1
ENV DEBIAN_FRONTEND=noninteractive PREFIX=/opt/electric_sheep
RUN apt-get update && apt-get install -y --no-install-recommends \
      autoconf bison build-essential ca-certificates curl dpkg-dev file \
      libffi-dev libgmp-dev libssl-dev libyaml-dev zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*
RUN set -eux; \
    minor="${RUBY_VERSION%.*}"; \
    curl -fsSLo /tmp/ruby.tar.gz \
      "https://cache.ruby-lang.org/pub/ruby/${minor}/ruby-${RUBY_VERSION}.tar.gz"; \
    echo "${RUBY_SHA256}  /tmp/ruby.tar.gz" | sha256sum -c -; \
    mkdir /tmp/ruby && tar -xzf /tmp/ruby.tar.gz -C /tmp/ruby --strip-components=1; \
    cd /tmp/ruby; \
    ./configure --prefix="${PREFIX}/embedded" --disable-install-doc \
      --enable-shared --without-gdbm --without-dbm; \
    make -j"$(nproc)"; \
    make install; \
    rm -rf /tmp/ruby /tmp/ruby.tar.gz; \
    "${PREFIX}/embedded/bin/ruby" -ropenssl -rpsych -rzlib -rfiddle \
      -e 'puts "#{RUBY_DESCRIPTION} / #{OpenSSL::OPENSSL_LIBRARY_VERSION}"'

FROM ruby AS app
ENV PATH=/opt/electric_sheep/embedded/bin:$PATH \
    BUNDLE_DEPLOYMENT=true \
    BUNDLE_WITHOUT=development:test \
    BUNDLE_PATH=/opt/electric_sheep/vendor/bundle \
    BUNDLE_GEMFILE=/opt/electric_sheep/app/Gemfile
WORKDIR /opt/electric_sheep/app
COPY Gemfile Gemfile.lock electric_sheep.gemspec LICENSE.txt README.md ./
COPY lib/electric_sheep/version.rb lib/electric_sheep/version.rb
RUN set -eux; \
    gem install --no-document bundler -v "$(tail -n1 Gemfile.lock | tr -d ' ')"; \
    bundle install --jobs "$(nproc)"; \
    rm -rf "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/gems/*/ext \
           "${BUNDLE_PATH}"/ruby/*/gems/*/spec "${BUNDLE_PATH}"/ruby/*/gems/*/test
COPY bin bin
COPY lib lib
COPY templates templates

FROM app AS package
ARG DIST_CODENAME
ARG GIT_REVISION=unknown
COPY packaging/debian /tmp/debian
RUN set -eux; \
    root=/tmp/pkg; prefix=/opt/electric_sheep; \
    version="$(ruby -r./lib/electric_sheep/version -e 'puts ElectricSheep::VERSION.sub(/\.(rc|beta|alpha|pre)/, "~\\1")')"; \
    arch="$(dpkg --print-architecture)"; \
    full_version="${version}-1~${DIST_CODENAME}"; \
    mkdir -p "${root}/DEBIAN" "${root}/usr/bin" "${root}/lib/systemd/system" \
             "${root}/usr/share/doc/electric-sheep" "${root}${prefix}"; \
    cp -a "${prefix}/." "${root}${prefix}/"; \
    find "${root}${prefix}" -type f \( -name '*.so' -o -perm -u+x \) \
      -exec sh -c 'file -b "$1" | grep -q ELF && strip --strip-unneeded "$1" || true' _ {} \; ; \
    sed "s/@REVISION@/${GIT_REVISION}/" /tmp/debian/electric_sheep.sh > "${root}/usr/bin/electric_sheep"; \
    chmod 0755 "${root}/usr/bin/electric_sheep"; \
    cp /tmp/debian/electric-sheep.service "${root}/lib/systemd/system/"; \
    cp LICENSE.txt "${root}/usr/share/doc/electric-sheep/copyright"; \
    for s in postinst prerm postrm; do install -m 0755 "/tmp/debian/$s" "${root}/DEBIAN/$s"; done; \
    # Compute shared library dependencies from the ELF files actually shipped
    mkdir -p /tmp/shlibs/debian; \
    printf 'Source: electric-sheep\n\nPackage: electric-sheep\nArchitecture: any\n' > /tmp/shlibs/debian/control; \
    elves="$(find "${root}${prefix}" -type f -exec sh -c 'file -b "$1" | grep -q "^ELF" && echo "$1"' _ {} \;)"; \
    shlibs="$(cd /tmp/shlibs && dpkg-shlibdeps -O --ignore-missing-info -l"${root}${prefix}/embedded/lib" $elves | sed 's/^shlibs:Depends=//')"; \
    size="$(du -sk --exclude=DEBIAN "${root}" | cut -f1)"; \
    sed -e "s/@VERSION@/${full_version}/" -e "s/@ARCH@/${arch}/" \
        -e "s/@SHLIBS@/${shlibs}/" -e "s/@SIZE@/${size}/" \
        /tmp/debian/control > "${root}/DEBIAN/control"; \
    cat "${root}/DEBIAN/control"; \
    mkdir -p /dist; \
    dpkg-deb --root-owner-group -Zxz --build "${root}" \
      "/dist/electric-sheep_${full_version}_${arch}.deb"; \
    dpkg-deb --info "/dist/electric-sheep_${full_version}_${arch}.deb"

FROM scratch AS dist
COPY --from=package /dist/ /
