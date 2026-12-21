{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  python3,
}:

python3.pkgs.buildPythonPackage rec {
  pname = "mistralai-vibe-harness";
  version = "0.1.44";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/17/c8/3b329b2eb1b6ae0eaeea658917c0a9740409cfc86ea427a35bac66bcd7db/mistralai_vibe_harness-${version}-cp312-abi3-manylinux_2_28_x86_64.whl";
    hash = "sha256-jCRwcX2yXvoWxyTtUZyzcv3eNGuEJWQ2g+WqOCSLeAE=";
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
