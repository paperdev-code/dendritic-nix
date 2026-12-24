{
  buildGoModule,
  buildNpmPackage,
  fetchFromGitHub,
  gtk4,
  lib,
  pkg-config,
  webkitgtk_6_0,
  wrapGAppsHook4,
}:
let
  version = "2.0.1";

  src = fetchFromGitHub {
    owner = "rmitchellscott";
    repo = "reManager";
    tag = "v${version}";
    hash = "sha256-shaqIwIrH3iqnb5JdjVo3pgVY7DFnfLgxWjS9kM/nhc=";
  };

  wails = fetchFromGitHub {
    owner = "wailsapp";
    repo = "wails";
    tag = "v3.0.0";
    hash = "sha256-7t4mFX9laPX2pvoom7qSCm/TxxPIWey2u0f3kDjqQFU=";
  };

  frontend = buildNpmPackage {
    pname = "remanager-frontend";
    inherit version src;
    sourceRoot = "source/frontend";
    npmDepsHash = "sha256-535c/2f6OtiZtlsQKlQfFMSivmMlSd3LRRXRbj9pPFg=";
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r dist/. "$out"/
      runHook postInstall
    '';
  };
in
buildGoModule {
  pname = "remanager";
  inherit version src;

  vendorHash = "sha256-6G6dPNGr6wyuS3XjZ35MgP/eRXo7u0jusJfcqP2bRkY=";

  subPackages = [ "." ];

  nativeBuildInputs = [
    pkg-config
    wrapGAppsHook4
  ];

  buildInputs = [
    gtk4
    webkitgtk_6_0
  ];

  tags = [ "production" ];

  postPatch = ''
    mkdir -p third_party
    cp -r --no-preserve=mode ${wails}/v3 third_party/wails-v3
    chmod -R u+w third_party/wails-v3
    for p in build/wails-patches/*.patch; do
      patch -p1 -d third_party/wails-v3 < "$p"
    done

    mkdir -p frontend/dist
    cp -r ${frontend}/. frontend/dist/
  '';

  postInstall = ''
    install -Dm644 ${src}/flatpak/io.scottlabs.reManager.desktop \
      $out/share/applications/io.scottlabs.reManager.desktop
    install -Dm644 ${src}/assets/icon.svg \
      $out/share/icons/hicolor/scalable/apps/io.scottlabs.reManager.svg
  '';

  meta.license = lib.licenses.gpl3Only;
  meta.mainProgram = "reManager";
}
