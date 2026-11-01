# Magpie for NixOS

Packages the pinned [upstream Magpie](https://github.com/yetone/magpie) source with nixpkgs `buildGoModule`.

## Packages

- `magpie-cli`: headless CLI, TUI, and web interface. Executable: `magpie-cli`.
- `magpie-app`: GTK 3/WebKitGTK desktop application and launcher. Executable: `magpie-app`.
- The default package and app are `magpie-cli`.

Both packages can be installed together. The flake exports an overlay and packages for `x86_64-linux` and `aarch64-linux`.

Every executable is wrapped with `MAGPIE_BUN` pointing at the packaged nixpkgs `bun`, which plugins run on.
Without it Magpie downloads its own Bun, which NixOS cannot start; with it Magpie's Bun downloads and updates stay off.
`magpie-app` also sets `WEBKIT_DISABLE_COMPOSITING_MODE=0` by default. Upstream otherwise turns WebKitGTK's GPU compositing off under Wayland or when no DRM render node opens. Export `WEBKIT_DISABLE_COMPOSITING_MODE=1` to turn it off again.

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
Its PATH adds the system profile to systemd's default, so magpie finds the agent CLIs it runs through, such as a system-wide Claude Code.
It stores HOME and XDG state beneath `/var/lib/magpie` with directory permissions `0700`, restarts on failure, and opens no firewall ports.
IPv6 addresses require brackets, for example `[::1]:3430`.

Find the web access link with `journalctl -u magpie`. Magpie generates a new access key at each start. `services.magpie.keyFile` keeps one key instead: systemd reads the file as the service starts, as root, and passes its contents to Magpie as `MAGPIE_WEB_KEY`, so a browser stays signed in across restarts.

The file holds one line of at least 16 characters from letters, digits and `-` `.` `_` `~`. `openssl rand -hex 16` writes one; a sops-nix secret works as is:

```nix
services.magpie.keyFile = config.sops.secrets.magpie-web-key.path;
```

The key file must live outside the Nix store, which the option enforces; the store is world-readable.

The web address does not change the separate gateway listener, which defaults to `127.0.0.1:3425`.
The service shares no GUI/CLI state or credentials, and simultaneous GUI and service processes can compete for the gateway port.
Set `MAGPIE_ADDR` in the relevant process environment when separate gateway listeners are needed.
A non-loopback web listener exposes an unencrypted administration interface; restrict access or use a TLS reverse proxy.

## Verification

```sh
nix flake check path:.
```

Checks build both packages for the current system, and the flake evaluates on every supported system.

The package build does not run upstream's complete Go test suite.

## Updating

`./update.sh` pins `package.nix` to the newest upstream `vX.Y.Z` tag, recomputes `hash` and `vendorHash`, and prints the tag; it prints nothing when the pin is current.

The `Update magpie` workflow runs it daily at 03:00 UTC and on manual dispatch. When the pin changes it builds both packages, pushes `chore(app): update magpie to <tag>` to `main` with the workflow token, and dispatches `Build and cache`, since pushes by that token trigger no workflow.
