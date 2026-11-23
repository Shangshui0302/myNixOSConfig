{
  lib,
  python3Packages,
  makeWrapper,
  hyprland,
  grim,
  wtype,
  systemd,
  wl-clipboard,
  imagemagick,
}:

python3Packages.buildPythonApplication rec {
  pname = "hypruse";
  version = "0.15.1";
  format = "pyproject";

  src = python3Packages.fetchPypi {
    inherit pname version;
    hash = "sha256-fPydxj3fb9dS86s7a+sRo00EYYWvBec+gwglhOCIoGo=";
  };

  nativeBuildInputs = [
    python3Packages.hatchling
    makeWrapper
  ];
  propagatedBuildInputs = [ python3Packages.mcp ];

  # 测试需要真实的 Hyprland 会话，构建期不跑。
  doCheck = false;

  postFixup = ''
    wrapProgram $out/bin/hypruse \
      --prefix PATH : ${
        lib.makeBinPath [
          hyprland
          grim
          wtype
          systemd
          wl-clipboard
          imagemagick
        ]
      }
  '';

  meta = {
    description = "Computer use for Hyprland: semantic desktop state plus vision and native Wayland input over MCP";
    homepage = "https://github.com/IlyasKhallouki/hypruse";
    license = lib.licenses.mit;
    mainProgram = "hypruse";
    platforms = [ "x86_64-linux" ];
  };
}
