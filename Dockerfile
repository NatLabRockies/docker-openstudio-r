# AUTHOR:           Nicholas Long
# DESCRIPTION:      OpenStudio R Base Container
#
# Optimization v4: Full Ubuntu 24.04 (noble) throughout — every stage and the
# final image are genuinely ubuntu:24.04, so downstream containers that do
# FROM openstudio-r:latest inherit Ubuntu 24.04 with glibc 2.39.
#
# Architecture:
#   Stage 1 (r-builder)    — compile R 4.4.0 to /opt/r     ─┐ BuildKit runs
#   Stage 2 (ruby-builder) — compile Ruby 3.2.2 to /opt/ruby ─┘ these in parallel
#   Stage 3 (final)        — ubuntu:24.04, COPY both in, install R packages
#                            via PPM noble pre-compiled binaries (fast!)
#
# Cold build: ~max(R compile, Ruby compile) + PPM package install
# Warm build (packages changed): ~2 min  (R+Ruby layers fully cached)
# Warm build (R version changed): ~15 min (Ruby+packages cached)

# ---------------------------------------------------------------------------
# Stage 1: compile R 4.4.0 — runs in parallel with ruby-builder
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS r-builder

ARG R_VERSION=4.4.0
ARG R_MAJOR=4
ARG R_SHA=ace4125f9b976d2c53bcc5fca30c75e30d4edc401584859cbadb080e72b5f030

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        gfortran \
        libblas-dev \
        libbz2-dev \
        libcairo2-dev \
        libcurl4-openssl-dev \
        libfontconfig1-dev \
        libjpeg-dev \
        liblapack-dev \
        liblzma-dev \
        libncurses-dev \
        libpango1.0-dev \
        libpcre2-dev \
        libpng-dev \
        libreadline-dev \
        libssl-dev \
        libtiff-dev \
        libxt-dev \
        libxml2-dev \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fSL -o R.tar.gz "http://cran.r-project.org/src/base/R-${R_MAJOR}/R-${R_VERSION}.tar.gz" \
    && echo "${R_SHA}  R.tar.gz" | sha256sum -c - \
    && mkdir /usr/src/R \
    && tar -xzf R.tar.gz -C /usr/src/R --strip-components=1 \
    && rm R.tar.gz \
    && cd /usr/src/R \
    && sed -i 's/NCONNECTIONS 128/NCONNECTIONS 2560/' src/main/connections.c \
    && ./configure \
        --prefix=/opt/r \
        --enable-R-shlib \
        --with-blas \
        --with-lapack \
    && make -j$(nproc) \
    && make install \
    && rm -rf /usr/src/R

# ---------------------------------------------------------------------------
# Stage 2: compile Ruby 3.2.2 — runs in parallel with r-builder
# ---------------------------------------------------------------------------
FROM ubuntu:24.04 AS ruby-builder

ARG RUBY_VERSION=3.2.2
ARG RUBY_MINOR=3.2

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
        autoconf \
        bison \
        build-essential \
        ca-certificates \
        curl \
        libbz2-dev \
        libffi-dev \
        libgdbm-dev \
        libncurses-dev \
        libreadline-dev \
        libssl-dev \
        libyaml-dev \
        zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

RUN curl -SLk "https://cache.ruby-lang.org/pub/ruby/${RUBY_MINOR}/ruby-${RUBY_VERSION}.tar.gz" \
        -o ruby.tar.gz \
    && tar -xzf ruby.tar.gz \
    && cd ruby-${RUBY_VERSION} \
    && ./configure --prefix=/opt/ruby --enable-shared \
    && make -j$(nproc) \
    && make install \
    && cd / && rm -rf ruby.tar.gz ruby-${RUBY_VERSION}

# ---------------------------------------------------------------------------
# Stage 3: final image — clean Ubuntu 24.04
# ---------------------------------------------------------------------------
FROM ubuntu:24.04
LABEL maintainer="Nicholas Long <nicholas.long@nlr.gov>"

ENV DEBIAN_FRONTEND=noninteractive

# Copy pre-built R and Ruby from their builder stages
COPY --from=r-builder /opt/r /opt/r
COPY --from=ruby-builder /opt/ruby /opt/ruby

ENV PATH="/opt/r/bin:/opt/ruby/bin:${PATH}"

# Register libR.so with the system linker so it's found without LD_LIBRARY_PATH
RUN echo "/opt/r/lib/R/lib" > /etc/ld.so.conf.d/r.conf && ldconfig

# Runtime libs R and Ruby need, plus build tools for source-package fallback
# and the same fonts/utilities as the original image.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        gfortran \
        git \
        imagemagick \
        libblas3 \
        libbz2-dev \
        libcairo2 \
        libcurl4-openssl-dev \
        libffi8 \
        libfontconfig1 \
        libgdbm6t64 \
        libglib2.0-0t64 \
        libgomp1 \
        libjpeg-dev \
        liblapack3 \
        liblzma5 \
        libncurses6 \
        libpango-1.0-0 \
        libpcre2-8-0 \
        libpng-dev \
        libreadline8t64 \
        libssl-dev \
        libtiff-dev \
        libxml2-dev \
        libxt6t64 \
        libyaml-dev \
        procps \
        tzdata \
        unzip \
        wget \
        zlib1g-dev \
        fonts-cabin \
        fonts-comfortaa \
        fonts-droid-fallback \
        fonts-font-awesome \
        fonts-freefont-otf \
        fonts-freefont-ttf \
        fonts-gfs-artemisia \
        fonts-gfs-complutum \
        fonts-gfs-didot \
        fonts-gfs-neohellenic \
        fonts-gfs-olga \
        fonts-gfs-solomos \
        fonts-inconsolata \
        fonts-junicode \
        fonts-lato \
        fonts-linuxlibertine \
        fonts-lobster \
        fonts-lobstertwo \
        fonts-oflb-asana-math \
        fonts-sil-gentium \
        fonts-sil-gentium-basic \
        fonts-stix \
    && rm -rf /var/lib/apt/lists/*

# Point R at Posit Package Manager for pre-compiled Ubuntu 24.04 (noble) binaries.
# Both the builder and final stages are genuine noble so glibc matches.
ENV POSIT_PPM_URL="https://packagemanager.posit.co/cran/__linux__/noble/latest"
RUN echo "options(repos = c(CRAN = '${POSIT_PPM_URL}'))" >> /opt/r/lib/R/etc/Rprofile.site

# Install R packages
ADD /base_packages.R base_packages.R
RUN Rscript base_packages.R
ADD /version.R version.R

CMD [ "/opt/r/bin/R" ]
