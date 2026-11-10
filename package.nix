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
  version = "unstable-2026-11-10";
  src = fetchFromGitHub {
    owner = "yetone";
    repo = "magpie";
    rev = "0842bc517e87027f1a34c76d722dee16ee1c0225";
    hash = "sha256-HHI9P6WQqVO4PIF6UQe1fbIPf2wwj4ZBxY7lKI263GA=";
  };
  vendorHash = "sha256-7DZfVhaRhh5jmgoBH20eanUkkKovfTJ3552RQqvQMqg=";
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
    "-X main.version=0842bc5"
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
