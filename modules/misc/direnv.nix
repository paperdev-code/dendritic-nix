{ config, ... }:
{
  modules.direnv.nixos = _: {
    services.angrr = {
      enable = true;
      period = "14d";
    };

    programs.direnv = {
      enable = true;
      loadInNixShell = true;
    };

    hjem.extraModules = [ config.modules.direnv.hjem ];
  };

  modules.direnv.hjem = _: {
    persistence.directories = [
      ".local/share/direnv"
    ];
  };
}
