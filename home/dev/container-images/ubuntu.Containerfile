FROM quay.io/toolbx/ubuntu-toolbox@sha256:2000ed7af9098f1792a37be694c5d28a5829e89f8e57533cc71f7cb44e009870

ARG STARSHIP_VERSION=1.25.1

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bash-completion bat bc btop build-essential bzip2 curl \
      desktop-file-utils dialog eza fd-find fish flatpak-xdg-utils fuse3 \
      fzf gawk git gnupg2 grc iproute2 iputils-ping language-pack-en less \
      libfuse2t64 libnotify-bin libnss-mdns libpulse0 lsof make man-db \
      manpages mesa-vulkan-drivers mtr neovim openssh-client pigz procps \
      python3-pip python3-venv ripgrep rsync sudo tcpdump time traceroute \
      tree unzip wget xauth xdg-utils xz-utils zip zoxide zsh && \
    curl --fail --location \
      "https://github.com/starship/starship/releases/download/v${STARSHIP_VERSION}/starship-x86_64-unknown-linux-gnu.tar.gz" \
      | tar --extract --gzip --directory /usr/local/bin starship && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# 让容器通过宿主挂载的 /run/avahi-daemon 解析局域网 .local 主机名。
RUN sed -i -E \
      's|^hosts:.*|hosts: files mdns4_minimal [NOTFOUND=return] dns|' \
      /etc/nsswitch.conf && \
    grep -qE '^hosts:.*mdns4_minimal' /etc/nsswitch.conf && \
    grep -n '^hosts:' /etc/nsswitch.conf
