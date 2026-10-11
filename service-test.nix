{ testers, module }:
testers.runNixOSTest {
  name = "magpie";
  nodes.machine = { pkgs, ... }: {
    imports = [ module ];
    programs.magpie.enable = true;
    programs.magpie-app.enable = true;
    services.magpie = {
      enable = true;
      package = (pkgs.callPackage ./package.nix { }).overrideAttrs (old: {
        postInstall = old.postInstall + ''
          mv "$out/bin/magpie-cli" "$out/bin/magpie-service"
        '';
        meta = old.meta // {
          mainProgram = "magpie-service";
        };
      });
      listenAddress = "127.0.0.1:13430";
    };
    systemd.services.magpie.environment.MAGPIE_WEB_KEY = "nixos-test-key-123456";
  };
  nodes.disabled = { ... }: {
    imports = [ module ];
  };
  testScript = ''
    start_all()
    disabled.succeed("test ! -e /etc/systemd/system/magpie.service")
    machine.wait_for_unit("magpie.service")
    machine.wait_for_open_port(13430)
    machine.succeed("magpie-cli --version; magpie-app --version")
    machine.succeed("curl --fail --location --cookie-jar /tmp/magpie-cookies 'http://127.0.0.1:13430/?k=nixos-test-key-123456' | grep -i '<html'")
    machine.fail("curl --fail --max-time 2 http://127.0.0.1:3430/")
    machine.succeed("test $(stat -c %U /var/lib/magpie) = magpie")
    machine.succeed("test $(stat -c %a /var/lib/magpie) = 700")
    machine.succeed("touch /var/lib/magpie/persistence-check; systemctl restart magpie")
    machine.wait_for_unit("magpie.service")
    machine.wait_for_open_port(13430)
    machine.succeed("curl --fail --location --cookie-jar /tmp/magpie-cookies 'http://127.0.0.1:13430/?k=nixos-test-key-123456' | grep -i '<html'")
    machine.succeed("test -e /var/lib/magpie/persistence-check")
  '';
}
