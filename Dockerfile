ARG BUILD_DIR="/tmp"
ARG BUILD_USER="nrt"

FROM public.ecr.aws/debian/debian:13.8 AS build

ARG BUILD_DIR
ARG BUILD_USER
ARG COREUTILS_GIT_URL="https://github.com/coreutils/coreutils.git"
ARG COREUTILS_VERSION="v9.12"

RUN groupadd -g 999 "${BUILD_USER}" && useradd -u 999 -G "${BUILD_USER}" -M -d /nonexistent -N "${BUILD_USER}" && \
    apt-get update && \
    apt-get install -y --no-install-recommends \
        autopoint autoconf automake bison ca-certificates gettext \
        gcc libc6-dev git gperf gzip help2man m4 make patch perl \
        tar texinfo wget xz-utils && \
    apt-get clean && rm -rf /var/cache/apt

USER ${BUILD_USER}

WORKDIR ${BUILD_DIR}

RUN git clone "${COREUTILS_GIT_URL}"

WORKDIR "${BUILD_DIR}/coreutils"

RUN git switch ${COREUTILS_VERSION} --detach && \
    ./bootstrap

ENV COMMON_FLAGS="-O3 -flto=auto -fPIE -fstack-protector-strong -fstack-clash-protection -ftrivial-auto-var-init=zero -ffunction-sections -fdata-sections"

ENV CFLAGS="${COMMON_FLAGS}"

ENV CPPFLAGS="-D_FORTIFY_SOURCE=3 -D_GLIBCXX_ASSERTIONS"
ENV CXXFLAGS="${COMMON_FLAGS}"

ENV LDFLAGS="-flto=auto -static-pie -Wl,-z,relro,-z,now,-z,noexecstack -Wl,--gc-sections"

RUN ./configure --enable-gcc-warnings=no --enable-no-install-program=stdbuf
RUN make -j"$(nproc)"

FROM scratch AS runtime

ARG BUILD_DIR
ARG BUILD_USER

COPY --from=builder /etc/group /etc/group
COPY --from=build /etc/passwd /etc/passwd
COPY --from=build /usr/share/zoneinfo/UTC /etc/timezone
COPY --from=build "${BUILD_DIR}/coreutils/src/tail" /bin/tail

USER ${BUILD_USER}

ENV PATH="/bin"

ENTRYPOINT ["tail"]
CMD ["--help"]
