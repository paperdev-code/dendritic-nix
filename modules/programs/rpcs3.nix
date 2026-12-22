{ inputs, ... }:
{
  modules.programs.rpcs3.hjem = { pkgs, ... }: {
    packages = [
      inputs.self.unfreePackages.${pkgs.stdenv.hostPlatform.system}.rpcs3
      pkgs.rusty-psn-gui
    ];

    persistence.directories = [
      ".config/rpcs3"
    ];
  };
}
