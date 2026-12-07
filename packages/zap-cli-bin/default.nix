{
  lib,
  stdenv,
  buildNpmPackage,
  darwin,
  fetchFromGitHub,
  nodejs_26,
  python3,
}:
buildNpmPackage {
  pname = "zap-cli-bin";
  version = "2026.11.20";
  nodejs = nodejs_26;

  src = fetchFromGitHub {
    owner = "project-chip";
    repo = "zap";
    rev = "d4e6b994ea6a0f4999f7f17d777d44f82c216871";
    hash = "sha256-kTKZ1S+Ar4Zf4K5uMLhREzWvAXtkMA8NE0qS51rc4rY=";
  };
  npmDepsHash = "sha256-Axo6Xv8Ff/yuB80kHwGRz+3t+xXxljgk1tYMkPx5sJk=";

  patches = [
    ./0001-dont-get-version-from-git.patch
    ./0002-read-version-without-git.patch
  ];

  nativeBuildInputs = [ python3 ] ++ lib.optional stdenv.hostPlatform.isDarwin darwin.sigtool;
  npmRebuildFlags = [ "--ignore-scripts" ];

  # Preserve the injected SEA blob and exclude the Node/npm build toolchain.
  dontPatchELF = true;
  dontStrip = true;
  disallowedReferences = [ nodejs_26 ];

  buildPhase = ''
    runHook preBuild

    npm pkg set "version=$version"
    patch --fuzz=0 -d node_modules/sqlite3/node_modules/node-addon-api -p1 < ${./0004-node-addon-api-fix-typed-array-enum.patch}
    npm rebuild sqlite3 --build-from-source
    node_modules/.bin/tsc
    install -Dm644 src-electron/db/zap-schema.sql dist/src-electron/db/zap-schema.sql
    cp -r src-electron/icons dist/src-electron/
    node_modules/.bin/quasar build

    patch --fuzz=0 -d node_modules/@yao-pkg/pkg -p1 < ${./0003-pkg-use-local-node.patch}
    node_modules/.bin/pkg --sea --targets host --public --compress GZip --output zap-cli .

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 zap-cli "$out/bin/zap-cli"
    ${lib.optionalString stdenv.hostPlatform.isDarwin ''
      codesign --force --sign - "$out/bin/zap-cli"
    ''}
    runHook postInstall
  '';

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    "$out/bin/zap-cli" --version
    "$out/bin/zap-cli" selfCheck --zcl matter --no-emoji
    runHook postInstallCheck
  '';

  meta = {
    description = "Standalone ZAP CLI for Project CHIP";
    homepage = "https://github.com/project-chip/zap";
    license = lib.licenses.asl20;
    mainProgram = "zap-cli";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
}
