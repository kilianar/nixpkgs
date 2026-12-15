{
  lib,
  rustPlatform,
  stdenv,
  pnpm_10,
  pnpmConfigHook,
  nodejs,
  makeWrapper,
  pkg-config,
  openssl,
  cacert,
  aws-lc,
  sqlcipher,
  zstd,
  wealthfolio,
}:

rustPlatform.buildRustPackage (
  finalAttrs:
  let
    frontend = stdenv.mkDerivation {
      pname = "wealthfolio-frontend";
      inherit (finalAttrs) version src;

      __structuredAttrs = true;
      strictDeps = true;

      inherit (wealthfolio) pnpmDeps;

      nativeBuildInputs = [
        nodejs
        pnpm_10
        pnpmConfigHook
      ];

      buildPhase = ''
        runHook preBuild

        export BUILD_TARGET=web
        pnpm --filter frontend... build

        runHook postBuild
      '';

      installPhase = ''
        runHook preInstall

        mkdir -p $out
        cp -R dist/* $out/

        runHook postInstall
      '';

      inherit (finalAttrs) meta;
    };
  in
  {
    __structuredAttrs = true;

    pname = "wealthfolio-server";

    inherit (wealthfolio)
      version
      src
      patches
      cargoDeps
      cargoRoot
      ;

    buildAndTestSubdir = "apps/server";

    env.OPENSSL_NO_VENDOR = "1";

    nativeBuildInputs = [
      makeWrapper
      pkg-config
    ];

    buildInputs = [
      openssl
      aws-lc
      sqlcipher
      zstd
    ];

    postPatch = ''
      # The configuration tests intentionally wipe the environment to simulate a blank slate.
      # This strips Nix's injected SSL_CERT_FILE. We use sed to patch the test files
      # so that whenever they clear the environment, they immediately re-inject the cert path.
      find apps/server/tests -type f -name "*.rs" -exec sed -i \
        -e 's/\.env_clear()/.env_clear().env("SSL_CERT_FILE", std::env::var("SSL_CERT_FILE").unwrap_or_default())/g' \
        {} +
    '';

    nativeCheckInputs = [ cacert ];

    postInstall = ''
      mkdir -p $out/share/wealthfolio/dist

      cp -R ${frontend}/* $out/share/wealthfolio/dist/

      wrapProgram $out/bin/wealthfolio-server \
        --set WF_STATIC_DIR "$out/share/wealthfolio/dist"
    '';

    passthru = { inherit frontend; };

    meta = {
      description = "Self-hosted web app for Wealthfolio";
      inherit (wealthfolio.meta)
        homepage
        changelog
        license
        platforms
        ;
      mainProgram = "wealthfolio-server";
      maintainers = with lib.maintainers; [ luuumine ];
    };
  }
)
