{
  lib,
  fetchFromGitHub,
  python3Packages,
  yt-dlp,
  deno,
}:

python3Packages.buildPythonApplication {
  pname = "agent-reach";
  version = "1.6.2";
  pyproject = true;

  src = fetchFromGitHub {
    owner = "Panniantong";
    repo = "Agent-Reach";
    rev = "3bf3f00078d32d023b3ee150906e7cd006312e8a"; # release/1.6.2
    hash = "sha256-cFII9K3/89QCVOvZFTGQrjnDFRC7IyJeoMx/Dpl6HV0=";
  };

  build-system = [ python3Packages.hatchling ];

  pythonRelaxDeps = [ "yt-dlp" ];

  dependencies = with python3Packages; [
    requests
    loguru
    pyyaml
    yt-dlp
  ];

  # Nixpkgs yt-dlp already uses this Deno by store path. Expose it to doctor,
  # which otherwise only checks the caller's PATH and reports a false warning.
  makeWrapperArgs = [
    "--prefix"
    "PATH"
    ":"
    (lib.makeBinPath [
      yt-dlp
      deno
    ])
  ];

  pythonImportsCheck = [
    "agent_reach"
    "agent_reach.cli"
  ];

  meta = {
    description = "Health checks and tool routing for AI agent internet access";
    homepage = "https://github.com/Panniantong/Agent-Reach";
    license = lib.licenses.mit;
    mainProgram = "agent-reach";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
