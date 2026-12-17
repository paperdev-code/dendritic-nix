{ config, inputs, ... }:
{
  modules.programs.steam.nixos = { pkgs, ... }: {
    programs.steam = {
      enable = true;
      extraCompatPackages = [
        pkgs.proton-ge-bin
      ];
      remotePlay.openFirewall = true;
    };

    environment.systemPackages = [
      pkgs.protontricks
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.lsfg-vk
    ];

    hjem.extraModules = [ config.modules.programs.steam.hjem ];
  };

  modules.programs.steam.hjem = _: {
    persistence.directories = [
      ".steam"
      ".local/share/Steam"
      ".config/lsfg-vk"
    ];
  };
}
