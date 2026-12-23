{
  lib,
  stdenvNoCC,
  unzip,
  python3,
  # 官方原生尺寸档共六档（逐文件解析验证：43 个文件全部一致）；默认全部保留，
  # 需要减小闭包体积时可传子集，如 sizes = [ 24 32 48 ]。
  sizes ? [
    24
    32
    48
    64
    96
    128
  ],
}:

# 「普通的鼠标指针」V1.5（修复版）Linux 版 —— B 站 up「HappyCadogt」制作的猫咪主题指针。
# 上游仅通过 bilibili 动态分发，无固定下载 URL；官方 _linux.zip 原样随包入库于
# ./cat-cursors/cat-cursors-v1.5-fix_linux.zip（见同目录 README.md 记录来源与 sha256），
# 构建时解压，再用 ./cat-cursors/slim_xcursor.py 按 sizes 参数过滤尺寸档（默认保留
# 全部六档原生尺寸 24/32/48/64/96/128，约 369MB；传子集可裁剪，脚本逐字节校验
# 像素、热点与帧延迟不变）。
# 主题为纯 XCursor 格式；Hyprland 在 hyprcursor 未命中时回退 XCursor 加载
# （与原 Bibata 主题相同路径），Home Manager 经 home.pointerCursor 链接到
# ~/.local/share/icons 与 ~/.icons。
#
# 上游许可：readme 声明「免费学习交流，传播请声明作者」，未给出 SPDX 标识；
# 仅作本机个人配置使用，不投稿 nixpkgs。

let
  # Simple Cursor Maker 导出时的上游目录名（附带哈希后缀）。
  upstreamThemeDir = "scm-regular-mouse-pointer-2d1c4525";
  # 安装后的主题 id，供 home.pointerCursor.name 引用。
  themeName = "cat-cursors";
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "cat-cursors";
  version = "1.5-fix";

  src = ./cat-cursors/cat-cursors-v1.5-fix_linux.zip;

  nativeBuildInputs = [
    unzip
    python3
  ];

  dontUnpack = true;

  installPhase = ''
    runHook preInstall

    mkdir -p source
    unzip -q ${finalAttrs.src} -d source

    python3 ${./cat-cursors/slim_xcursor.py} \
      "source/${upstreamThemeDir}" \
      "$out/share/icons/${themeName}" \
      ${lib.concatStringsSep " " (map toString sizes)}

    runHook postInstall
  '';

  meta = {
    description = "Cat cursor theme (普通的鼠标指针) by HappyCadogt, official Linux XCursor export, size-trimmed";
    # 上游未给出 SPDX 许可证；readme 允许免费传播但要求声明作者。
    license = lib.licenses.unfreeRedistributable;
    platforms = lib.platforms.linux;
  };
})
