{ pkgs, ... }:

let
  cachixCacheName = "magpie";
in
{
  name = "magpie";

  packages = with pkgs; [
    cachix
    just
  ];

  cachix.push = cachixCacheName;

  env.CACHIX_CACHE_NAME = cachixCacheName;

  git-hooks = {
    enable = true;
    hooks = {
      convco = {
        enable = true;
      };
    };
  };
}
