{
  lib,
  buildGoModule,
  callPackage,
  fetchFromGitHub,
  pkg-config,
  wrapGAppsHook3,
  gtk3,
  webkitgtk_4_1,
  makeDesktopItem,
  makeWrapper,
  bun,
  gui ? false,
}:
let
  executable = if gui then "magpie-app" else "magpie-cli";
in
(buildGoModule {
  pname = executable;
  version = "unstable-2026-11-14";
  src = fetchFromGitHub {
    owner = "yetone";
    repo = "magpie";
    rev = "8ed2ae030c99110f0bbc013d8977451405907bab";
    hash = "sha256-E74Iiffdah9vACDmpgwyB4AXOCQ9LmdoxqAM19nytDs=";
  };
  vendorHash = "sha256-nxO7lvPHI5L8iHuVfjPBjSUOui/OdlQ/9uGW/7GpmtE=";
  subPackages = [ "." ];
  tags =
    if gui then
      [
        "production"
        "gtk3"
      ]
    else
      [ "nogui" ];
  env.CGO_ENABLED = if gui then "1" else "0";
  nativeBuildInputs =
    lib.optionals gui [
      pkg-config
      wrapGAppsHook3
    ]
    ++ [ makeWrapper ];
  buildInputs = lib.optionals gui [
    gtk3
    webkitgtk_4_1
  ];
  ldflags = [
    "-s"
    "-w"
    "-X main.version=8ed2ae0"
  ];
  doCheck = false;
  preFixup = lib.optionalString gui ''
    gappsWrapperArgs+=(
      --set MAGPIE_BUN ${lib.getExe bun}
      --set-default WEBKIT_DISABLE_COMPOSITING_MODE 0
    )
  '';
  postFixup = lib.optionalString (!gui) ''
    for exe in "$out"/bin/*; do
      wrapProgram "$exe" --set MAGPIE_BUN ${lib.getExe bun}
    done
  '';
  postInstall = ''
    mv "$out/bin/magpie" "$out/bin/${executable}"
  ''
  + lib.optionalString gui ''
    mkdir -p "$out/share/icons/hicolor/512x512/apps"
    go run build/icon/gen.go app 512 "$out/share/icons/hicolor/512x512/apps/magpie.png"
    mkdir -p "$out/share/applications"
    cp ${
      makeDesktopItem {
        name = "magpie";
        desktopName = "Magpie";
        exec = "magpie-app";
        icon = "magpie";
        categories = [ "Development" ];
        terminal = false;
      }
    }/share/applications/* "$out/share/applications/"
  '';
  meta = {
    description = "AI agent model manager and local gateway";
    homepage = "https://github.com/yetone/magpie";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = executable;
  };
}).overrideAttrs
  (
    lib.optionalAttrs gui {
      goModules = (callPackage ./package.nix { }).goModules;
    }
  )
