{
  lib,
  fetchurl,
  python3,
}:

python3.pkgs.buildPythonPackage rec {
  pname = "mistralai-otel-observability";
  version = "0.5.2";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/a9/53/735e125476740043b5f5978b6989defbeea57e40f514c2c30798f409b1c7/mistralai_otel_observability-${version}-py3-none-any.whl";
    hash = "sha256-poK+6dI1Lz9jB4p8zx3o06TG9ejG0zWT0haoqmCwYp4=";
  };

  dependencies = with python3.pkgs; [
    opentelemetry-api
    opentelemetry-sdk
    opentelemetry-exporter-otlp-proto-http
  ];

  # locked nixpkgs provides OpenTelemetry 1.43.0, older than the upstream pin.
  pythonRelaxDeps = [ "opentelemetry-api" ];

  pythonImportsCheck = [ "mistralai.observability.otel" ];

  meta = {
    description = "OTLP-first Mistral AI observability SDK";
    homepage = "https://github.com/mistralai/client-python";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
}
