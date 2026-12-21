# syntax=docker/dockerfile:1

# robostage with Sonic Pi beside it, for a server: the app, Sonic Pi without
# its GUI (kept running by bin/sonic-pi-headless) and the stream of its sound
# into the browser, all in one container. They share loopback, so the app
# talks OSC to Sonic Pi and hears its chord reports as it does on a laptop.
#
#   docker build -t robostage .
#   docker run --rm --shm-size=1g -p 3000:3000 -p 8189:8189 \
#     -e SECRET_KEY_BASE=$(openssl rand -hex 64) -e DISABLE_SSL=1 \
#     -e STREAM_HOSTS=<an address your browser reaches this machine at> \
#     -v robostage_storage:/rails/storage robostage
#   docker exec -it <container> bin/rails login:set
#
# The app asks for a login there (LOGIN=0 turns that off for a try at home).
# --shm-size: JACK and the engine talk over shared memory, and Docker's 64 MB
# are not enough.

ARG RUBY_VERSION=4.0.10
FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

WORKDIR /rails

# What the app needs, then what Sonic Pi's AppImage lacks on a slim Debian,
# the sound card in software (JACK) and the encoder for the stream.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      ca-certificates curl libjemalloc2 procps sqlite3 \
      libasound2t64 libyaml-0-2 jackd2 libjack-jackd2-0 \
      gstreamer1.0-tools gstreamer1.0-plugins-base gstreamer1.0-plugins-good \
      gstreamer1.0-plugins-bad gstreamer1.0-rtsp && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test"

# Sonic Pi comes as an AppImage with its own Ruby; unpacked, it needs no FUSE.
# An AppImage marks itself in three bytes of its ELF header, and an emulator
# takes it for no program at all because of them ("Exec format error" when
# building for x64 on an ARM machine). Blanked once the hash is checked, they
# are not missed: unpacking does not look at them.
FROM base AS sonic-pi
ARG SONIC_PI_VERSION=v5.0.0
ARG TARGETARCH
RUN arch=$([ "$TARGETARCH" = "amd64" ] && echo x64 || echo "$TARGETARCH") && \
    name="Sonic-Pi-for-Linux-${arch}-${SONIC_PI_VERSION}" && \
    cd /tmp && \
    curl -fsSLO "https://sonic-pi.net/files/releases/${SONIC_PI_VERSION}/${name}.AppImage" && \
    curl -fsSLO "https://sonic-pi.net/files/releases/${SONIC_PI_VERSION}/${name}-hashes.txt" && \
    grep -qi "$(sha256sum "${name}.AppImage" | cut -d' ' -f1)" "${name}-hashes.txt" && \
    printf '\0\0\0' | dd of="${name}.AppImage" bs=1 seek=8 conv=notrunc status=none && \
    chmod +x "${name}.AppImage" && \
    "./${name}.AppImage" --appimage-extract >/dev/null && \
    mv squashfs-root /opt/sp && \
    rm "${name}.AppImage"

# mediamtx serves the stream to the browser over WebRTC.
FROM base AS mediamtx
ARG MEDIAMTX_VERSION=v1.21.4
ARG TARGETARCH
RUN curl -fsSL "https://github.com/bluenviron/mediamtx/releases/download/${MEDIAMTX_VERSION}/mediamtx_${MEDIAMTX_VERSION}_linux_${TARGETARCH}.tar.gz" \
    | tar xz -C /usr/local/bin mediamtx

FROM base AS build

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

COPY Gemfile Gemfile.lock .ruby-version ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile -j 1 --gemfile

COPY . .
RUN bundle exec bootsnap precompile -j 1 app/ lib/ && \
    SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

FROM base

COPY --from=sonic-pi /opt/sp /opt/sp
COPY --from=mediamtx /usr/local/bin/mediamtx /usr/local/bin/mediamtx

# Where bin/sonic-pi-headless finds Sonic Pi, and where the app finds its
# state. The AppImage's libraries are for Sonic Pi's own processes only:
# anything else dies on them.
ENV SONIC_PI_ROOT="/opt/sp/usr/share/sonic-pi" \
    SONIC_PI_LIBS="/opt/sp/usr/lib:/opt/sp/usr/ruby/lib" \
    SONIC_PI_RUBY="/opt/sp/usr/ruby/bin/ruby" \
    SONIC_PI_STATUS="/tmp/sonic-pi-headless.json" \
    JACK_NO_AUDIO_RESERVATION="1" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash
USER 1000:1000

COPY --chown=rails:rails --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --chown=rails:rails --from=build /rails /rails

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# The app and the stream's sound (ICE over TCP). The browser's offer for the
# stream goes through the app.
EXPOSE 3000 8189
# bin/rails server, not Puma alone: the listener for Sonic Pi's chord reports
# starts only inside a Rails server.
CMD ["./bin/rails", "server", "-b", "0.0.0.0"]
