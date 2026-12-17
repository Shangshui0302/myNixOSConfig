{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  python3,
}:

# 上游只通过 PyPI 发布预编译产物：manylinux wheel 内含 Python 包、Unified Harness
# 原生扩展（mistralai_vibe_local_harness/_native.abi3.so）与 Rust TUI
# （vibe/_bin/vibe-rs）。这里直接安装官方 wheel，省掉本地重建 Rust TUI 与 V8 原生
# 扩展；代价是版本跟随 PyPI 产物，且需要 autoPatchelf 处理两个预编译 ELF。
python3.pkgs.buildPythonApplication (finalAttrs: {
  pname = "mistral-vibe";
  version = "3.2.4";
  format = "wheel";

  src = fetchurl {
    # PyPI 的不可变文件 URL（同 pypi.org JSON API 里 x86_64 manylinux 产物）。
    url = "https://files.pythonhosted.org/packages/fc/2b/b39fedd6f7aa590f76bb10d38ac33b3ec945b0e8dc4ed0b8baa6be3a1b57/mistral_vibe-${finalAttrs.version}-cp312-abi3-manylinux_2_28_x86_64.whl";
    hash = "sha256-f5AWE82jiREBbj/B17q2QYMOGE7ZlhNo7WuuWHKF0Fo=";
    # 单一 84 MB 文件；家用网络对长连接敏感，下载中途断开时多给几次机会。
    curlOptsList = [
      "--retry"
      "10"
      "--retry-delay"
      "2"
      "--retry-all-errors"
      "--connect-timeout"
      "30"
    ];
  };

  nativeBuildInputs = [ autoPatchelfHook ];

  # 两个预编译 ELF 只额外依赖 libstdc++/libgcc_s。
  buildInputs = [ stdenv.cc.cc.lib ];

  # 上游用精确 pin（==）锁依赖；nixpkgs 提供各自最新稳定版，按 nixpkgs 的做法放宽。
  pythonRelaxDeps = true;
  pythonRemoveDeps = [
    # nixpkgs 未打包，vibe 也未 import
    "opentelemetry-exporter-otlp-common"
    # harness 已随 wheel 内置为 mistralai_vibe_local_harness
    "mistralai-vibe-harness"
    # 本版本的代码没有 import 它，全树 grep 无引用
    "mistralai-otel-observability"
  ];

  dependencies =
    with python3.pkgs;
    [
      agent-client-protocol
      annotated-types
      anyio
      attrs
      authlib
      beautifulsoup4
      brotli
      cachetools
      certifi
      cffi
      charset-normalizer
      click
      croniter
      cryptography
      eval-type-backport
      filelock
      gitdb
      gitpython
      giturlparse
      google-auth
      googleapis-common-protos
      h11
      httpcore
      httpcore2
      httpx
      httpx2
      humanize
      idna
      jaraco-classes
      jaraco-context
      jaraco-functools
      jeepney
      joserfc
      jsonpatch
      jsonpath-python
      jsonpointer
      jsonschema
      jsonschema-specifications
      keyring
      markdownify
      mcp
      mcp-types
      miniaudio
      mistralai
      more-itertools
      opentelemetry-api
      opentelemetry-exporter-http-transport
      opentelemetry-exporter-otlp-proto-common
      opentelemetry-exporter-otlp-proto-http
      opentelemetry-proto
      opentelemetry-sdk
      opentelemetry-semantic-conventions
      packaging
      pexpect
      protobuf
      ptyprocess
      pyasn1
      pyasn1-modules
      pycparser
      pydantic
      pydantic-core
      pydantic-settings
      pyjwt
      python-dateutil
      python-dotenv
      python-multipart
      pyyaml
      referencing
      requests
      rfc8785
      rpds-py
      secretstorage
      sentry-sdk
      setproctitle
      six
      smmap
      socksio
      soupsieve
      sse-starlette
      starlette
      structlog
      tenacity
      tomlkit
      tree-sitter
      tree-sitter-bash
      truststore
      typing-extensions
      typing-inspection
      urllib3
      uuid-utils
      uvicorn
      watchfiles
      websockets
    ];

  pythonImportsCheck = [ "vibe" ];

  meta = {
    description = "Minimal CLI coding agent by Mistral (official manylinux wheel)";
    homepage = "https://github.com/mistralai/mistral-vibe";
    changelog = "https://github.com/mistralai/mistral-vibe/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "vibe";
    platforms = [ "x86_64-linux" ];
  };
})

