{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  python3,
}:

python3.pkgs.buildPythonPackage rec {
  pname = "mistralai-vibe-harness";
  version = "0.1.49";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/1b/8a/7d6bd07d58cbe7421f77d0785779cf77f30bf5521055858f36568423c1b6/mistralai_vibe_harness-${version}-cp312-abi3-manylinux_2_28_x86_64.whl";
    hash = "sha256-X2j0YX1pcrWIpuBoTkEJG7XRV9UXDvhTXePm6IhGXqI=";
  };

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];

  dependencies = with python3.pkgs; [
    httpx
    httpx2
    jsonpatch
    mcp
    mistralai
    pydantic
    pyyaml
    structlog
    tenacity
  ];

  pythonImportsCheck = [ "mistralai.vibe.harness" ];

  meta = {
    description = "Mistral Vibe Harness runtime & bindings";
    homepage = "https://github.com/mistralai/mistral-vibe";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
  };
}
