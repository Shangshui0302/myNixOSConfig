{
  lib,
  fetchurl,
  python3,
}:

python3.pkgs.buildPythonPackage rec {
  pname = "opentelemetry-exporter-otlp-common";
  version = "0.66b1";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/fc/39/8c23d67665c762aa51840fa06f86e902e8f6f1693bc8d7e3d98cd6e2f753/opentelemetry_exporter_otlp_common-${version}-py3-none-any.whl";
    hash = "sha256-AP+FksOny3Kf8/3H/6EjcsJDvfIWPoDBgJlNDHvYPuk=";
  };

  dependencies = with python3.pkgs; [
    opentelemetry-sdk
    opentelemetry-exporter-http-transport
  ];

  # locked nixpkgs provides older OpenTelemetry packages; relax only these pins.
  pythonRelaxDeps = [
    "opentelemetry-sdk"
    "opentelemetry-exporter-http-transport"
  ];

  pythonImportsCheck = [ "opentelemetry.exporter.otlp.common" ];

  meta = {
    description = "OpenTelemetry OTLP HTTP export utilities";
    homepage = "https://github.com/open-telemetry/opentelemetry-python/tree/main/exporter/opentelemetry-exporter-otlp-common";
    license = lib.licenses.asl20;
    platforms = lib.platforms.all;
  };
}
