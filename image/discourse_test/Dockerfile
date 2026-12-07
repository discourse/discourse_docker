ARG from_tag=discourse/base:build

FROM $from_tag AS base
ENV RAILS_ENV=test

WORKDIR /var/www/discourse
ENV LANG=en_US.UTF-8

# configure Git to suppress warnings
RUN sudo -E -u discourse -H git config --global user.email "you@example.com" &&\
    sudo -E -u discourse -H git config --global user.name "Your Name"

# Include postgres on test images
RUN --mount=type=tmpfs,target=/var/log \
  apt-get -y update && DEBIAN_FRONTEND=noninteractive apt-get -y install \
  postgresql-${PG_MAJOR} postgresql-contrib-${PG_MAJOR} postgresql-${PG_MAJOR}-pgvector \
  postgresql-${PG_MAJOR_OLD} postgresql-contrib-${PG_MAJOR_OLD} postgresql-${PG_MAJOR_OLD}-pgvector

# Install Redis
RUN apt-get -y update && DEBIAN_FRONTEND=noninteractive apt-get -y install redis

RUN chown -R discourse . &&\
    chown -R discourse /var/run/postgresql &&\
    bundle config unset deployment &&\
    bundle config unset without

FROM base AS browser-tools

COPY prepare-browser-gemfile.rb /tmp/prepare-browser-gemfile.rb
RUN install -d -o discourse -g discourse /opt/browser-tools &&\
    sudo -E -u discourse -H ruby /tmp/prepare-browser-gemfile.rb Gemfile.lock /opt/browser-tools/Gemfile &&\
    if [ -f /opt/browser-tools/Gemfile ]; then \
      sudo -E -u discourse -H env BUNDLE_GEMFILE=/opt/browser-tools/Gemfile BUNDLE_PATH=/opt/browser-tools/bundle \
        bundle install --jobs $(nproc --ignore=1); \
    else \
      pnpm install --frozen-lockfile --ignore-scripts --filter @discourse/playwright-runner; \
    fi

FROM base AS with_browsers

ENV PLAYWRIGHT_BROWSERS_PATH=/home/discourse/.cache/ms-playwright
RUN --mount=type=bind,from=browser-tools,source=/opt/browser-tools,target=/opt/browser-tools \
    --mount=type=bind,from=browser-tools,source=/var/www/discourse,target=/var/www/discourse \
    --mount=type=tmpfs,target=/var/log \
    --mount=type=tmpfs,target=/var/cache/apt \
    --mount=type=tmpfs,target=/var/lib/apt \
    if [ -f /opt/browser-tools/Gemfile ]; then \
      apt-get -y update &&\
      DEBIAN_FRONTEND=noninteractive apt-get -y install --no-install-recommends \
        ffmpeg xvfb xauth fonts-noto-color-emoji fonts-unifont libfontconfig1 libfreetype6 xfonts-scalable \
        fonts-liberation fonts-ipafont-gothic fonts-wqy-zenhei fonts-tlwg-loma-otf fonts-freefont-ttf \
        libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libatspi2.0-0t64 libcairo2 libcups2t64 \
        libdbus-1-3 libdrm2 libgbm1 libglib2.0-0t64 libnspr4 libnss3 libpango-1.0-0 libx11-6 \
        libxcb1 libxcomposite1 libxdamage1 libxext6 libxfixes3 libxkbcommon0 libxrandr2 &&\
      export BUNDLE_GEMFILE=/opt/browser-tools/Gemfile BUNDLE_PATH=/opt/browser-tools/bundle \
        BUNDLE_FROZEN=true MINI_CAPYBARA_BROWSER_CACHE=/home/discourse/.cache/mini_capybara_driver &&\
      sudo -E -u discourse -H bundle exec mini_capybara_driver install chromium &&\
      sudo -E -u discourse -H bundle exec mini_capybara_driver install chromium --headless-shell; \
    else \
      node_modules/.bin/playwright install-deps chromium &&\
      sudo -E -u discourse -H node_modules/.bin/playwright install --no-shell chromium; \
    fi

FROM with_browsers AS release

RUN cd /var/www/discourse &&\
    sudo -u discourse bundle config --local deployment true &&\
    sudo -u discourse bundle config --local path ./vendor/bundle &&\
    sudo -u discourse bundle config --local with migrations &&\
    sudo -u discourse bundle install --jobs $(nproc --ignore=1) &&\
    sudo -E -u discourse -H /bin/bash -c 'CI=1 pnpm install'

RUN cd /var/www/discourse && sudo -E -u discourse -H bundle exec rake plugin:install_all_official &&\
    LOAD_PLUGINS=1 sudo -E -u discourse -H bundle exec rake plugin:install_all_gems

ENTRYPOINT ["sudo", "-E", "-u", "discourse", "-H", "ruby", "script/docker_test.rb"]
