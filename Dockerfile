# syntax=docker/dockerfile:1
# Production image for ThumpNation (runs on Cloudflare Containers or any Docker host).
# Cloudflare Containers need linux/amd64.

ARG RUBY_VERSION=3.3.14
FROM --platform=linux/amd64 docker.io/library/ruby:$RUBY_VERSION-slim AS base

WORKDIR /rails

# Runtime packages: libpq for PostgreSQL, jemalloc for lower memory use.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl libjemalloc2 libpq5 && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD="/usr/lib/x86_64-linux-gnu/libjemalloc.so.2"

# ---------- build stage ----------
FROM base AS build

ARG NODE_VERSION=22
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libpq-dev libyaml-dev pkg-config ca-certificates gnupg && \
    curl -fsSL https://deb.nodesource.com/setup_${NODE_VERSION}.x | bash - && \
    apt-get install --no-install-recommends -y nodejs && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Gems. A Gemfile.lock is created on first install if the repo doesn't have one yet.
COPY Gemfile Gemfile.lock* ./
RUN if [ ! -f Gemfile.lock ]; then BUNDLE_DEPLOYMENT=0 bundle lock --add-platform x86_64-linux; fi && \
    bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

# JavaScript packages (esbuild, React, Tailwind).
COPY package.json package-lock.json* ./
RUN if [ -f package-lock.json ]; then npm ci; else npm install; fi

COPY . .

RUN bundle exec bootsnap precompile app/ lib/

# Build JS/CSS and fingerprint assets without needing real secrets or a database.
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

RUN rm -rf node_modules

# ---------- final image ----------
FROM base

COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    mkdir -p db log storage tmp && \
    chown -R rails:rails db log storage tmp
USER 1000:1000

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Cloudflare's Container class forwards traffic to this port (defaultPort in cloudflare/src/index.ts).
ENV PORT=8080
EXPOSE 8080
CMD ["./bin/rails", "server", "-b", "0.0.0.0", "-p", "8080"]
