# Magpie for NixOS

Packages the pinned [upstream Magpie](https://github.com/yetone/magpie) source with nixpkgs `buildGoModule`.
The layout follows the sibling Paseo project's flake and NixOS module.

## Packages

- `magpie-cli`: headless CLI, TUI, and web interface. Executable: `magpie-cli`.
- `magpie-app`: GTK 3/WebKitGTK desktop application and launcher. Executable: `magpie-app`.
- The default package and app are `magpie-cli`.

Both packages can be installed together. The flake exports an overlay and packages for `x86_64-linux` and `aarch64-linux`.

Every executable is wrapped with `MAGPIE_BUN` set to the packaged nixpkgs `bun`, which plugins run on:
without it Magpie downloads Bun's own Linux build, whose dynamic linker NixOS does not provide
(`exit status 127: Could not start dynamically linked executable`, the `stub-ld` error).
Setting it also leaves Magpie's own Bun downloads and updates off.

```sh
nix build path:.#magpie-cli path:.#magpie-app
nix run path:. -- --version
nix run path:.#magpie-app
```

## NixOS

Add this flake as `inputs.magpie` in your system flake. Import its module:

```nix
{ inputs, pkgs, ... }:
{
  imports = [ inputs.magpie.nixosModules.default ];

  programs.magpie.enable = true;
  programs.magpie-app.enable = true;

  services.magpie = {
    enable = true;
    package = inputs.magpie.packages.${pkgs.stdenv.hostPlatform.system}.magpie-cli;
    listenAddress = "127.0.0.1:3430";
  };
}
```

All three enable options default to `false`. `services.magpie.package` defaults to this module's CLI package.
Neither program option is required for the service. A package override must provide Magpie's `web` command and set `meta.mainProgram`.

The service runs `web --addr <listenAddress> --no-open` as the dedicated `magpie` user.
It stores HOME and XDG state beneath `/var/lib/magpie`, with directory permissions `0700`.
It restarts on failure. It does not open firewall ports.
IPv6 addresses require brackets, for example `[::1]:3430`.

Find the web access link with `journalctl -u magpie`. Upstream generates a new access key at each start.
To retain a key, use a protected systemd `EnvironmentFile` containing `MAGPIE_WEB_KEY` with at least 16 characters.
Do not put secrets in Nix expressions or the Nix store.

The web address does not change the separate gateway listener, which defaults to `127.0.0.1:3425`.
The service does not share personal GUI/CLI state or credentials. Simultaneous GUI and service processes can compete for the gateway port.
Set `MAGPIE_ADDR` in the relevant process environment when separate gateway listeners are needed.
A non-loopback web listener exposes an unencrypted administration interface; restrict access or use a TLS reverse proxy.

## Verification

```sh
nix flake check path:.
```

Checks build both packages and run a NixOS VM test. The test covers disabled service behavior,
both packages installed together, a package override with a different executable name,
a custom web port, authenticated HTTP access, state permissions, and restart persistence.

The package build does not run upstream's complete Go test suite. The VM test exercises the packaged web service.
