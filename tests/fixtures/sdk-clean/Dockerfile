FROM ubuntu:24.04@sha256:541f4bc68ba6724c7bbf055e3f8e9fd1be134f690a5521a22e7904249ed82f09
# A fresh distro image, rather than the contributor's populated development host.
RUN ! command -v gcc && ! command -v pkg-config && ! command -v python3 && ! command -v node
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential pkg-config libuv1-dev curl ca-certificates \
    && rm -rf /var/lib/apt/lists/*
COPY run.sh /usr/local/bin/gandr-clean-proof
ENTRYPOINT ["/bin/bash", "/usr/local/bin/gandr-clean-proof"]
