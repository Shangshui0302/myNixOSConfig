{
  lib,
  fetchurl,
  appimageTools,
  imagemagick,
}:

# Token Monitor 是 Electron 应用，上游只在 GitHub Release 发 AppImage，
# AUR 的 token-monitor-bin 也只是解包 AppImage 搬进 /opt。这里走与
# vibe-desktop 相同的路线：appimageTools.wrapType2 构建期解包、运行期用
# FHS 环境执行 AppRun，不必逐个 patch Electron/Chromium 的动态库。
# 版本刻意与迁移前容器内已验证的 0.114.0 保持一致，数据格式不跨版本；
# 升级只改 version 与 hash（上游发版频繁，注意跟进）。
let
  pname = "token-monitor";
  version = "0.114.0";

  src = fetchurl {
    url = "https://github.com/Javis603/token-monitor/releases/download/v${version}/Token-Monitor-${version}.AppImage";
    # 本地 paru 缓存中的同一文件经 nix hash file 计算，并与 AUR PKGBUILD 的
    # sha256（b11708f0…bf27）一致。
    hash = "sha256-sRcI8Pu6GtH4R90jACEjx0432qpRQgDjSzndbdnUvyc=";
  };

  # wrapType2 内部会解包同一份 src；这里复用同一 derivation 读取图标。
  appimageContents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  nativeBuildInputs = [ imagemagick ];

  extraInstallCommands = ''
    install -Dm444 ${appimageContents}/usr/share/icons/hicolor/1024x1024/apps/token-monitor.png \
      $out/share/icons/hicolor/1024x1024/apps/${pname}.png

    # 上游只提供 1024x1024；Noctalia 等启动器不扫描该尺寸，补充标准目录。
    magick ${appimageContents}/usr/share/icons/hicolor/1024x1024/apps/token-monitor.png \
      -resize 512x512 ${pname}-512.png
    install -Dm444 ${pname}-512.png $out/share/icons/hicolor/512x512/apps/${pname}.png
    magick ${appimageContents}/usr/share/icons/hicolor/1024x1024/apps/token-monitor.png \
      -resize 256x256 ${pname}-256.png
    install -Dm444 ${pname}-256.png $out/share/icons/hicolor/256x256/apps/${pname}.png

    mkdir -p $out/share/applications
    cat > $out/share/applications/${pname}.desktop <<EOF
    [Desktop Entry]
    Type=Application
    Name=Token Monitor
    Comment=Real-time token, cost, and AI limits widget with multi-device sync for Claude Code, Codex, OpenCode and more.
    Exec=${pname} --ozone-platform=wayland %U
    Icon=${pname}
    Terminal=false
    Categories=Development;
    StartupWMClass=Token Monitor
    EOF
  '';

  meta = {
    description = "Real-time token, cost, and AI limits widget (official AppImage)";
    homepage = "https://github.com/Javis603/token-monitor";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "token-monitor";
    platforms = [ "x86_64-linux" ];
  };
}
