{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.services.magpie;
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
        # systemd's default PATH reaches no system binary: without the
        # system profile, magpie finds none of the CLIs it runs through
        # (Claude Code, Cursor's, Grok's, Devin's) and its Claude sign-in
        # fails with "install Claude Code first" on a machine that has one.
        # Only these two are added, through the `path` option: it merges
        # with the default PATH systemd gives every service
        # (nixos/lib/systemd-lib.nix, serviceConfig), where assigning
        # `environment.PATH` outright conflicts with it at one priority.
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
          ExecStart = utils.escapeSystemdExecArgs [
            (lib.getExe cfg.package)
            "web"
            "--addr"
            cfg.listenAddress
            "--no-open"
          ];
          Restart = "on-failure";
          RestartSec = 5;
          UMask = "0077";
        };
      };
    })
  ];
}
