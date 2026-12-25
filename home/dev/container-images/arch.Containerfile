FROM quay.io/toolbx/arch-toolbox:latest

ARG PARU_BIN_COMMIT=1f8f309d0a77ce6ff76d39900a0bc0a8b564cd71

# 前置国内高速 Arch 镜像站，保留上游源作兜底，避免 fastly.mirror.pkgbuild.com 超时。
RUN printf '%s\n' \
      'Server = https://mirrors.tuna.tsinghua.edu.cn/archlinux/$repo/os/$arch' \
      'Server = https://mirrors.nju.edu.cn/archlinux/$repo/os/$arch' \
      'Server = https://mirrors.ustc.edu.cn/archlinux/$repo/os/$arch' \
      | cat - /etc/pacman.d/mirrorlist > /etc/pacman.d/mirrorlist.new && \
    mv /etc/pacman.d/mirrorlist.new /etc/pacman.d/mirrorlist && \
    pacman -Syu --noconfirm && \
    pacman -S --needed --noconfirm \
      base-devel bash-completion bat bc btop curl desktop-file-utils eza \
      fastfetch fd fish flatpak-xdg-utils fontconfig fuse2 fzf git \
      glibc-locales grc inetutils libnotify libpulse lsof man-db man-pages \
      mesa mtr neovim nodejs npm nss-mdns openssh pigz plocate ripgrep rsync \
      starship sudo tcpdump time traceroute tree unzip vte-common \
      vulkan-intel vulkan-radeon wget words xdg-utils xorg-xauth zip zoxide && \
    useradd --create-home builder && \
    printf 'builder ALL=(ALL) NOPASSWD: ALL\n' > /etc/sudoers.d/90-image-builder && \
    chmod 0440 /etc/sudoers.d/90-image-builder

# distrobox/Arch 基础镜像装了 nss-mdns，但 nsswitch.conf 不引用它，所以容器里解析不了
# 局域网 .local 主机名（症状：容器内 ssh/git/dsh-ssh 报 getaddrinfo ENOTFOUND xxx.local）。
# mdns4_minimal 必须排在 resolve/dns 之前，否则 .local 查询会先被判成 NOTFOUND 而终止。
# 末尾两条 grep 是断言：基础镜像若换掉这行，构建会直接失败而不是静默失效。
RUN sed -i -E \
      's|^hosts:.*|hosts: mymachines mdns4_minimal [NOTFOUND=return] resolve [!UNAVAIL=return] files myhostname dns|' \
      /etc/nsswitch.conf && \
    grep -qE '^hosts:.*mdns4_minimal' /etc/nsswitch.conf && \
    grep -n '^hosts:' /etc/nsswitch.conf

USER builder
WORKDIR /tmp

# 使用预编译 paru-bin，避免在构建镜像时拉取和编译整套 Rust 工具链。
RUN git clone https://aur.archlinux.org/paru-bin.git && \
    git -C paru-bin checkout "$PARU_BIN_COMMIT" && \
    cd paru-bin && \
    makepkg --syncdeps --install --noconfirm --needed

USER root
WORKDIR /

RUN userdel --remove builder && \
    rm -f /etc/sudoers.d/90-image-builder && \
    pacman -Scc --noconfirm
