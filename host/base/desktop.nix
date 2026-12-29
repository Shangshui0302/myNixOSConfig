{
  config,
  lib,
  pkgs,
  ...
}:

let
  plasma = config.services.desktopManager.plasma6.enable;
in

{
  # 共享桌面基础：keyring / 字体 / X server。

  # Both desktop variants share one wallet; desktop detection must not choose
  # a different encryption key for the same browser profile.
  services.gnome.gnome-keyring.enable = false;
  # KWallet provides Secret Service, not an SSH agent. Cache unlocked keys
  # in the native per-user OpenSSH agent for both desktop variants.
  programs.ssh.startAgent = true;
  services.dbus.packages = [
    pkgs.kdePackages.kwallet
    # KWallet 6.31 ships org.kde.secretservicecompat, but generic libsecret
    # clients also need activation by the standard Secret Service bus name.
    (pkgs.writeTextDir "share/dbus-1/services/org.freedesktop.secrets.service" ''
      [D-BUS Service]
      Name=org.freedesktop.secrets
      Exec=${pkgs.kdePackages.kwallet}/bin/ksecretd
    '')
  ];
  environment.etc."xdg/kwalletrc".text = ''
    [KSecretD]
    Enabled[$i]=true
  '';
  # greetd and SDDM include login's PAM stack. TTY-based greetd needs force_run.
  security.pam.services.login.kwallet = {
    enable = true;
    forceRun = !plasma;
  };
  # Plasma already starts this upstream helper; UWSM/niri need an explicit hook.
  systemd.user.services.plasma-kwallet-pam = lib.mkIf (!plasma) {
    description = "Unlock KWallet from login credentials";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session-pre.target" ];
    before = [ "xdg-desktop-portal.service" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.kdePackages.kwallet-pam}/libexec/pam_kwallet_init";
    };
  };

  # 系统级默认打开方式（生成 /etc/xdg/mimeapps.list），同时保留用户层 ~/.config/mimeapps.list 可写。
  # 不启用 HM 的整份 mimeapps.list 管理，避免把用户文件锁成只读。
  xdg.mime.defaultApplications =
    let
      imageViewer = "org.gnome.gthumb.desktop";
      textEditor = "nvim.desktop";
      mediaPlayer = "mpv.desktop";
      browser = "google-chrome.desktop";
      pdfViewer = "org.gnome.Papers.desktop";
      ebookReader = "com.github.johnfactotum.Foliate.desktop";
      archiveManager = if plasma then "org.kde.ark.desktop" else "org.gnome.FileRoller.desktop";
      # 办公套件默认用 ONLYOFFICE（用户层 home/productivity/office.nix 安装，
      # 主桌面与 NextKDE 经共享 home/base.nix 均可用）。2026-12-28 添加：
      # 原先办公格式无明确默认，WPS 注册大量 MimeType 后 Strata 兜底误选 WPS。
      officeSuite = "onlyoffice-desktopeditors.desktop";
      # 辅助函数：把同一组 MIME 映射到同一个 .desktop
      bind = app: mimes: lib.genAttrs mimes (_: app);
    in
    {
      "inode/directory" =
        if plasma then "org.kde.dolphin.desktop" else "io.github.lgse.Strata.desktop";
    }
    // bind archiveManager [
      "application/zip"
      "application/x-tar"
      "application/gzip"
      "application/x-bzip2"
      "application/x-xz"
      "application/zstd"
      "application/x-compressed-tar"
      "application/x-bzip-compressed-tar"
      "application/x-xz-compressed-tar"
      "application/x-zstd-compressed-tar"
      "application/x-7z-compressed"
      "application/vnd.rar"
      "application/x-rar"
    ]
    // bind browser [
      "text/html"
      "application/xhtml+xml"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
    ]
    // bind pdfViewer [
      "application/pdf"
      "application/x-ext-pdf"
      "image/vnd.djvu"
      "image/vnd.djvu+multipage"
    ]
    // bind ebookReader [
      "application/epub+zip"
      "application/x-mobipocket-ebook"
      "application/vnd.amazon.mobi8-ebook"
      "application/x-fictionbook+xml"
      "application/x-zip-compressed-fb2"
    ]
    // bind imageViewer [
      "image/png"
      "image/apng"
      "image/jpeg"
      "image/webp"
      "image/gif"
      "image/bmp"
      "image/svg+xml"
      "image/avif"
      "image/heif"
      "image/heic"
      "image/tiff"
      "image/jxl"
      "image/x-ico"
      "image/vnd.microsoft.icon"
    ]
    // bind textEditor [
      "text/plain"
      "text/markdown"
      "text/x-nix"
      "text/x-python"
      "text/x-shellscript"
      "application/x-shellscript"
      "application/x-sh"
      "application/json"
      "application/toml"
      "application/x-yaml"
      "application/xml"
      "text/xml"
    ]
    // bind mediaPlayer [
      "audio/mpeg"
      "audio/flac"
      "audio/ogg"
      "audio/wav"
      "audio/x-wav"
      "audio/mp4"
      "audio/x-m4a"
      "audio/aac"
      "audio/opus"
      "audio/webm"
      "video/mp4"
      "video/x-matroska"
      "video/webm"
      "video/quicktime"
      "video/x-msvideo"
    ]
    // bind officeSuite [
      # Word
      "application/msword"
      "application/msword-template"
      "application/vnd.ms-word"
      "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
      "application/vnd.openxmlformats-officedocument.wordprocessingml.template"
      # Excel
      "application/vnd.ms-excel"
      "application/vnd.ms-excel.sheet.macroEnabled.12"
      "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
      "application/vnd.openxmlformats-officedocument.spreadsheetml.template"
      # PowerPoint
      "application/vnd.ms-powerpoint"
      "application/vnd.openxmlformats-officedocument.presentationml.presentation"
      "application/vnd.openxmlformats-officedocument.presentationml.slideshow"
      "application/vnd.openxmlformats-officedocument.presentationml.template"
      # ODF
      "application/vnd.oasis.opendocument.text"
      "application/vnd.oasis.opendocument.spreadsheet"
      "application/vnd.oasis.opendocument.presentation"
      # RTF
      "application/rtf"
    ];

  # 主桌面的手机互联；原生模块同时安装 KDE Connect 并开放发现所需端口。
  programs.kdeconnect.enable = true;

  environment.variables = {
    EDITOR = "nvim";
    SUDO_EDITOR = "nvim";
    STEAM_FORCE_DESKTOPUI_SCALING = "2.0";
  };

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    GDK_BACKEND = "wayland";
  };

  # ── 无障碍（AT-SPI）+ Wayland 键盘注入 ────────────────────────────────────
  # DSH 的 computer-use（cua-driver 原生后端）靠 AT-SPI 读界面元素树；没有
  # org.a11y.Bus 时 health_report 的 ax_capability 会失败，只剩"整屏截图+坐标
  # 点击"。三件事必须齐：
  #   1) 模块：拉起 a11y 总线的 systemd 用户服务
  #   2) 模块的 services.dbus.packages：把 org.a11y.Bus 的激活服务文件注册进会话总线
  #   3) pathsToLink：下文把 /share/dbus-1 并进已有的 pathsToLink 行
  # wtype：Wayland 虚拟键盘注入器。cua-driver 自带键盘走 libei / portal
  # RemoteDesktop，而 xdg-desktop-portal-hyprland 未实现该接口（实测 20s 超时），
  # 故桌面键盘注入由 wtype 承担。已实测：wtype 打字 + Enter 提交，在健康的
  # fcitx5 输入上下文里可完整写入应用（含空格/数字/符号）。
  # 注意：系统 profile 在 distrobox 容器内不可见（/run/current-system 不存在），
  # 容器侧需按 /nix/store/*-wtype-*/bin/wtype 动态取用。
  services.gnome.at-spi2-core.enable = true;
  # 官方模块只做 systemd.packages（把单元链接进 /etc/systemd/user），并不启用它，
  # 单元状态是 "linked-runtime; preset: ignored" / inactive。而
  # org.a11y.Bus.service 是 SystemdService=at-spi-dbus-bus.service 的惰性激活，
  # dbus-broker 的用户实例不会替我们把它拉起来 —— 实测 D-Bus 激活拿不到名字，
  # 必须 systemctl --user start 才起。故显式加入 default.target（与同目录
  # gcr-ssh-agent.nix 的做法一致）。
  systemd.user.services.at-spi-dbus-bus.wantedBy = [ "default.target" ];
  environment.systemPackages = [
    pkgs.wtype
    # 供 Strata 的可信系统目录检测（integrations/localsend）与桌面共用；避免 HM 重复声明。
    pkgs.localsend
  ]
  ++ lib.optionals (!plasma) (
    with pkgs.kdePackages;
    [
      kwallet
      kwallet-pam
      kwalletmanager
    ]
  );

  services.xserver.enable = true;
  services.xserver.xkb.layout = "us";

  # /share/dbus-1：AT-SPI 的 org.a11y.Bus 激活服务文件（默认 pathsToLink 白名单
  # 不含它，缺了则会话总线激活不了 a11y 总线 → cua-driver 的 ax_capability 失败）。
  environment.pathsToLink = [ "/share/dbus-1" ];

  # Fonts
  fonts.packages = with pkgs; [
    wqy_zenhei wqy_microhei
    noto-fonts-cjk-sans noto-fonts-cjk-serif
    source-han-serif source-han-sans

    inter source-serif
    noto-fonts-color-emoji
    lxgw-wenkai sarasa-gothic
    arphic-ukai arphic-uming
    eb-garamond libertine
    nerd-fonts.jetbrains-mono nerd-fonts.fira-code
    nerd-fonts.caskaydia-mono nerd-fonts.iosevka
    nerd-fonts.geist-mono nerd-fonts.monaspace
    nerd-fonts.zed-mono nerd-fonts.symbols-only
    font-awesome
  ];

  services.libinput.enable = true;

  # 屏幕录制：启用原生 gpu-screen-recorder 模块，自动为 gsr-kms-server 创建
  # cap_sys_admin+ep wrapper，避免走 pkexec/polkit 认证导致录制卡超时。
  # 保留 pkexec setuid wrapper 供其他管理员提权/Polkit 验证场景使用。
  security.polkit.enablePkexecWrapper = true;
  programs.gpu-screen-recorder.enable = true;

  # 专用 agent Chrome profile（~/.local/share/chrome-agent）共用于 playwright-cdp 与
  # OpenCLI。Chrome 137+ 已移除 --load-extension，无法在启动参数里加载扩展，因此用
  # 企业策略从 Web Store 强制安装 OpenCLI，免去新 profile 里手点“加载已解压”。
  environment.etc."opt/chrome/policies/managed/opencli.json".text = builtins.toJSON {
    ExtensionInstallForcelist = [ "ildkmabpimmkaediidaifkhjpohdnifk" ];
  };
}
