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
  version = "unstable-2026-11-02";
  src = fetchFromGitHub {
    owner = "yetone";
    repo = "magpie";
    rev = "46a13f8375a0e47addc5a384889c4cc229d8a94a";
    hash = "sha256-5FFpSeRSdCy2X08MJ44XQy2ESoawIa06LTmC7wZn7+o=";
  };
  vendorHash = "sha256-fAVNgay0hsvngLYD0loNxNEOpeX1cRnblvtBn1qlt24=";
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
    "-X main.version=46a13f8"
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
