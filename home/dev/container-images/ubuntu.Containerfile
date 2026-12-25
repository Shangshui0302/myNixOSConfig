FROM quay.io/toolbx/ubuntu-toolbox:24.04

ARG STARSHIP_VERSION=1.25.1

# 切换为国内高速 Ubuntu 镜像站（DEB822 ubuntu.sources），加速构建与后续 apt 维护。
RUN if [ -f /etc/apt/sources.list.d/ubuntu.sources ]; then \
      sed -i -E \
        's|https?://(archive\|security)\.ubuntu\.com/ubuntu/?|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' \
        /etc/apt/sources.list.d/ubuntu.sources; \
    fi && \
    apt-get update && \
    DEBIAN_FRONTEND=noninteractive apt-get full-upgrade -y && \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bash-completion bat bc btop build-essential bzip2 ca-certificates curl \
      desktop-file-utils dialog eza fd-find fish flatpak-xdg-utils fontconfig \
      fuse3 fzf gawk git gnupg2 grc iproute2 iputils-ping language-pack-en \
      less libfuse2t64 libnotify-bin libnss-mdns libpulse0 lsof make man-db \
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
