{
  lib,
  fetchurl,
  appimageTools,
}:

# Vibe Desktop 是 Electron 应用，上游只发 AppImage 与 .deb。appimageTools.wrapType2
# 在构建期解包 AppImage，运行期用 FHS 环境执行 AppRun，所以不必逐个 patch Electron
# 与 Chromium 的动态库；附带的 rg、vibe-app-server、音频 helper 随解包产物一起保留。
let
  pname = "vibe-desktop";
  version = "1.9.0";

  src = fetchurl {
    url = "https://storage.googleapis.com/mistralai-ci-desktop-app/vibe-${version}-x86_64-linux.AppImage";
    hash = "sha256-kt0jX2SgWBIdLGPUuYweRLzJbBalJcfZPIzfW7JREeo=";
  };

  # wrapType2 内部会解包同一份 src；这里复用同一 derivation 读取图标。
  appimageContents = appimageTools.extract { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # vendor 的 native-keymap 绑定需要 libxkbfile（默认 FHS 集合只有 libX11），
  # 缺它时 Electron 侧 dlopen 失败并退回不存在的 Debug 路径。
  extraPkgs = pkgs: [ pkgs.libxkbfile ];

  extraInstallCommands = ''
    install -Dm444 ${appimageContents}/usr/share/icons/hicolor/512x512/apps/le-chat-desktop.png \
      $out/share/icons/hicolor/512x512/apps/${pname}.png

    mkdir -p $out/share/applications
    cat > $out/share/applications/${pname}.desktop <<EOF
    [Desktop Entry]
    Type=Application
    Name=Vibe
    GenericName=AI assistant
    Comment=Desktop client for Mistral AI Vibe
    Exec=${pname} %U
    Icon=${pname}
    Terminal=false
    Categories=Utility;
    StartupWMClass=ai.mistral.lechat.desktop
    MimeType=x-scheme-handler/lechat;
    EOF
  '';

  meta = {
    description = "Mistral Vibe desktop client (official AppImage)";
    homepage = "https://github.com/mistralai/mistral-vibe";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "vibe-desktop";
    platforms = [ "x86_64-linux" ];
  };
}
