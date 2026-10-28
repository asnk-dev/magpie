{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.services.magpie;
  keyFile = cfg.keyFile != null;
  # `magpie web` takes its key from the environment alone, so a key file is
  # read as the service starts and handed over as MAGPIE_WEB_KEY
  webArgs = [
    (lib.getExe cfg.package)
    "web"
    "--addr"
    cfg.listenAddress
    "--no-open"
  ];
in
{
  options = {
    programs.magpie.enable = lib.mkEnableOption "the Magpie CLI";
    programs.magpie-app.enable = lib.mkEnableOption "the Magpie desktop application";
    services.magpie = {
      enable = lib.mkEnableOption "the Magpie web service";
      package = lib.mkOption {
        type = lib.types.package;
        default = pkgs.callPackage ./package.nix { };
        defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { }";
        description = "Magpie CLI package used by the web service.";
      };
      listenAddress = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1:3430";
        example = "0.0.0.0:3430";
        description = "Web listening address, including the port. Use brackets around IPv6 addresses.";
      };
      keyFile = lib.mkOption {
        type = lib.types.nullOr lib.types.externalPath;
        default = null;
        example = "/run/secrets/magpie-web-key";
        description = ''
          File holding the web access key: one line of at least 16 characters,
          letters, digits and `-` `.` `_` `~` only.

          Unset, magpie web generates a key at each start and prints it with the
          link in the journal. Set it to keep one key across restarts, so a
          browser stays signed in — a sops-nix secret, for example. systemd
          reads the file as root, as the service starts; its contents become
          `MAGPIE_WEB_KEY`. Must live outside the Nix store.
        '';
      };
    };
  };
  config = lib.mkMerge [
    {
      environment.systemPackages =
        lib.optional config.programs.magpie.enable (pkgs.callPackage ./package.nix { })
        ++ lib.optional config.programs.magpie-app.enable (pkgs.callPackage ./package.nix { gui = true; });
    }
    (lib.mkIf cfg.enable {
      users.groups.magpie = { };
      users.users.magpie = {
        isSystemUser = true;
        group = "magpie";
        home = "/var/lib/magpie";
      };
      systemd.services.magpie = {
        description = "Magpie web service";
        wantedBy = [ "multi-user.target" ];
        wants = [ "network-online.target" ];
        after = [ "network-online.target" ];
        # the agent CLIs magpie runs through are on the system profile
        path = [
          pkgs.coreutils
          config.system.path
        ];
        environment = {
          HOME = "/var/lib/magpie";
          XDG_CONFIG_HOME = "/var/lib/magpie/config";
          XDG_CACHE_HOME = "/var/lib/magpie/cache";
          XDG_DATA_HOME = "/var/lib/magpie/data";
          XDG_STATE_HOME = "/var/lib/magpie/state";
        };
        serviceConfig = {
          User = "magpie";
          Group = "magpie";
          StateDirectory = "magpie";
          StateDirectoryMode = "0700";
          WorkingDirectory = "/var/lib/magpie";
          LoadCredential = lib.optional keyFile "webKey:${cfg.keyFile}";
          ExecStart = utils.escapeSystemdExecArgs (
            if keyFile then
              [
                (pkgs.writeShellScript "magpie-web" ''
                  MAGPIE_WEB_KEY="$(cat "$CREDENTIALS_DIRECTORY/webKey")" || exit 1
                  if [ -z "$MAGPIE_WEB_KEY" ]; then
                    echo "services.magpie.keyFile is empty" >&2
                    exit 1
                  fi
                  export MAGPIE_WEB_KEY
                  exec ${lib.escapeShellArgs webArgs}
                '')
              ]
            else
              webArgs
          );
          Restart = "on-failure";
          RestartSec = 5;
          UMask = "0077";
        };
      };
    })
  ];
}
