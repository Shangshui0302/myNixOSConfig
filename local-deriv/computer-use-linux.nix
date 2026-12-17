{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  glibc,
}:

let
  version = "0.7.72";
  release = "https://github.com/agent-sh/computer-use-linux/releases/download/v${version}";

  # 上游只发裸二进制（无 tarball），三个产物各带一个 .sha256。
  mainBin = fetchurl {
    url = "${release}/computer-use-linux-x86_64-unknown-linux-gnu";
    hash = "sha256-KCB09vgcp31LwZUWUDoz0xuvJpaZ4XA/ql9mcWNZG5Q=";
  };
  indicatorBin = fetchurl {
    url = "${release}/computer-use-linux-indicator-x86_64-unknown-linux-gnu";
    hash = "sha256-IzbbzUweDTOYjoMQS2V4KF/l5Am9QlK1qorvCf3SYMg=";
  };
  cosmicBin = fetchurl {
    url = "${release}/computer-use-linux-cosmic-x86_64-unknown-linux-gnu";
    hash = "sha256-JP14dKQnQGagZepho784Ucvvxo9xKOxINidIsHPivgQ=";
  };
in
stdenv.mkDerivation {
  pname = "computer-use-linux";
  inherit version;

  dontUnpack = true;

  nativeBuildInputs = [ autoPatchelfHook ];
  # 三个二进制都只链接 glibc（libc/libm/libpthread/libdl），其余能力走
  # D-Bus（AT-SPI）与 /dev/uinput。
  buildInputs = [ glibc ];

  installPhase = ''
    runHook preInstall
    install -Dm755 ${mainBin} $out/bin/computer-use-linux
    install -Dm755 ${indicatorBin} $out/bin/computer-use-linux-indicator
    install -Dm755 ${cosmicBin} $out/bin/computer-use-linux-cosmic
    runHook postInstall
  '';

  meta = {
    description = "Native Linux desktop control for AI agents over MCP, Pi tools, and CLI";
    homepage = "https://github.com/agent-sh/computer-use-linux";
    license = lib.licenses.mit;
    mainProgram = "computer-use-linux";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
