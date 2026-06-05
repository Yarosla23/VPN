ARG RUBY_VERSION=3.4.2
ARG NODE_VERSION=20.19.4

FROM node:${NODE_VERSION}-slim AS node

FROM ruby:${RUBY_VERSION}

WORKDIR /rails

COPY --from=node /usr/local/bin/ /usr/local/bin/
COPY --from=node /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -sf ../lib/node_modules/corepack/dist/yarn.js /usr/local/bin/yarn && \
    ln -sf ../lib/node_modules/corepack/dist/yarnpkg.js /usr/local/bin/yarnpkg

ENV BUNDLE_PATH=/usr/local/bundle \
    RAILS_LOG_TO_STDOUT=1 \
    RAILS_SERVE_STATIC_FILES=1

COPY Gemfile Gemfile.lock ./
COPY vendor/cache ./vendor/cache
RUN bundle install --local

COPY package.json yarn.lock .yarnrc.yml ./
RUN corepack yarn install --immutable

COPY . .
RUN corepack yarn build && corepack yarn build:css

ENTRYPOINT ["/rails/bin/docker-entrypoint"]

EXPOSE 3000

CMD ["./bin/rails", "server", "-b", "0.0.0.0"]
