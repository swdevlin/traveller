# syntax=docker/dockerfile:1
# check=error=true

# This Dockerfile is designed for production, not development. Use with Kamal or build'n'run by hand:
# docker build -t traveller .
# docker run -d -p 80:80 -e RAILS_MASTER_KEY=<value from config/master.key> --name traveller traveller

# For a containerized dev environment, see Dev Containers: https://guides.rubyonrails.org/getting_started_with_devcontainer.html

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version
ARG RUBY_VERSION=3.4.13

FROM node:24-bookworm AS elm_build

WORKDIR /starmap

COPY frontend/starmap/elm.json frontend/starmap/package.json frontend/starmap/package-lock.json ./
RUN npm ci

COPY frontend/starmap ./
# Two-pass terser minification after --optimize, per Elm's official asset-size
# guide (https://github.com/elm/compiler/blob/master/hints/optimize.md) — the
# first pass strips Elm-specific dead code terser can't otherwise see (the
# F2-F9/A2-A9 wrapper calls), the second mangles names.
RUN --mount=type=cache,target=/root/.elm \
    npx elm make src/Main.elm --output=starmap-unminified.js --optimize && \
    npx terser starmap-unminified.js --compress "pure_funcs=[F2,F3,F4,F5,F6,F7,F8,F9,A2,A3,A4,A5,A6,A7,A8,A9],pure_getters,keep_fargs=false,unsafe_comps,unsafe" | \
    npx terser --mangle --output starmap.js


FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

# Rails app lives here
WORKDIR /rails

# Install base packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libvips42 librsvg2-2 librsvg2-bin fontconfig sqlite3 python3 python3-venv && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Dedicated, pinned venv for the rulebook PDF extractor (libexec/extract_rulebook.py) —
# isolated from the system interpreter, versions pinned in requirements-rulebooks.txt.
COPY requirements-rulebooks.txt ./
RUN python3 -m venv /opt/rulebook-extractor && \
    /opt/rulebook-extractor/bin/pip install --no-cache-dir -r requirements-rulebooks.txt
ENV RULEBOOK_PYTHON="/opt/rulebook-extractor/bin/python"

# Install fonts for SVG rasterisation (Orbitron + JetBrains Mono + Inter)
# Sources: google/fonts variable instances, JetBrains/JetBrainsMono, google/fonts inter
RUN mkdir -p /usr/local/share/fonts/orbitron /usr/local/share/fonts/jetbrains-mono /usr/local/share/fonts/inter && \
    curl -fsSL -o "/usr/local/share/fonts/orbitron/Orbitron[wght].ttf" \
      "https://github.com/google/fonts/raw/main/ofl/orbitron/Orbitron%5Bwght%5D.ttf" && \
    curl -fsSL -o /usr/local/share/fonts/jetbrains-mono/JetBrainsMono-Regular.ttf \
      "https://github.com/JetBrains/JetBrainsMono/raw/master/fonts/ttf/JetBrainsMono-Regular.ttf" && \
    curl -fsSL -o /usr/local/share/fonts/jetbrains-mono/JetBrainsMono-Italic.ttf \
      "https://github.com/JetBrains/JetBrainsMono/raw/master/fonts/ttf/JetBrainsMono-Italic.ttf" && \
    curl -fsSL -o "/usr/local/share/fonts/inter/Inter[opsz,wght].ttf" \
      "https://github.com/google/fonts/raw/main/ofl/inter/Inter%5Bopsz%2Cwght%5D.ttf" && \
    fc-cache -f

# Set production environment variables and enable jemalloc for reduced memory usage and latency.
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# Throw-away build stage to reduce size of final image
FROM base AS build

# Install packages needed to build gems
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libssl-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Install application gems
COPY Gemfile Gemfile.lock vendor ./

RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    # -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
    bundle exec bootsnap precompile -j 1 --gemfile

# Copy application code
COPY . .

COPY --from=elm_build /starmap/starmap.js /rails/public/starmap.js

# Precompile bootsnap code for faster boot times.
# -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
RUN bundle exec bootsnap precompile -j 1 app/ lib/

# Precompiling assets for production without requiring secret RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 APARTMENT_DISABLE_INIT=1 ruby bin/rails assets:precompile




# Final stage for app image
FROM base

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash
USER 1000:1000

# Copy built artifacts: gems, application
COPY --chown=rails:rails --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --chown=rails:rails --from=build /rails /rails

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start server via Thruster by default, this can be overwritten at runtime
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]
