# Ubuntu shell for the rxpsm32 ChipFoundry OpenFrame project (podman or docker).
# Build and enter with ./podman-shell.sh. The repo is mounted at /work; files you create there keep your user id.
FROM docker.io/library/ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# Basic tools, Python for the cf CLI, and the open EDA tools Ubuntu packages (handy for quick looks; the precheck and
# the flow pin their own tool versions).
RUN apt-get update && apt-get install -y --no-install-recommends \
        bash-completion build-essential ca-certificates curl git git-lfs gzip less make nano openssh-client \
        python3 python3-pip python3-venv rsync sudo tar unzip vim wget xz-utils zip \
        klayout magic netgen-lvs \
    && rm -rf /var/lib/apt/lists/*

# ChipFoundry CLI (`cf`) in its own venv, on PATH for every user.
RUN python3 -m venv /opt/cf \
    && /opt/cf/bin/pip install --no-cache-dir --upgrade pip \
    && /opt/cf/bin/pip install --no-cache-dir 'chipfoundry-cli>=2'
ENV PATH=/opt/cf/bin:$PATH

# A user with passwordless sudo, so `podman run --userns=keep-id` maps it to your host user.
ARG USERNAME=dev
RUN useradd -m -s /bin/bash "$USERNAME" \
    && echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/$USERNAME \
    && chmod 0440 /etc/sudoers.d/$USERNAME

WORKDIR /work
CMD ["/bin/bash", "-l"]
