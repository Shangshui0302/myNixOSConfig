{
  lib,
  fetchurl,
  python3,
}:

python3.pkgs.buildPythonPackage rec {
  pname = "mistralai-otel-observability";
  version = "0.6.1";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/ff/f8/7bea7d5936b075e9c624ed569b1f10922af175300a0af74cfcc1249654d4/mistralai_otel_observability-${version}-py3-none-any.whl";
    hash = "sha256-gGdzXhSzzFrrKqbwBPMCsfYypSoqdfpUbWuOIBzXoE0=";
  };

  dependencies = with python3.pkgs; [
    opentelemetry-api
    opentelemetry-sdk
    opentelemetry-exporter-otlp-proto-http
  ];

  # 0.6.1 pins opentelemetry-api>=1.45.1; locked nixpkgs provides 1.43.0,
  # older than the upstream pin, so relax this dependency.
  pythonRelaxDeps = [ "opentelemetry-api" ];

  pythonImportsCheck = [ "mistralai.observability.otel" ];

  meta = {
    description = "OTLP-first Mistral AI observability SDK";
    homepage = "https://github.com/mistralai/client-python";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
}
