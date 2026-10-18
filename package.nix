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
  version = "unstable-2026-10-17";
  src = fetchFromGitHub {
    owner = "yetone";
    repo = "magpie";
    rev = "d783df46cbac9021e26a6bd71ca0b55544552eb2";
    hash = "sha256-WF4kQx48zW+eWbleefd7TNNhdAaIJBSPhK9azvJrH3Q=";
  };
  vendorHash = "sha256-pBk3sQZ9/1sVdz2ZteBGgQrI49fDfgsQ8ur7pzM477A=";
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
    "-X main.version=d783df4"
  ];
  doCheck = false;
  preFixup = lib.optionalString gui ''
    gappsWrapperArgs+=(--set MAGPIE_BUN ${lib.getExe bun})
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
    install -Dm644 internal/gui/icon.png "$out/share/icons/hicolor/64x64/apps/magpie.png"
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
