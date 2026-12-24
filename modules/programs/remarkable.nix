{ inputs, ... }:
{
  modules.programs.remarkable.hjem = { pkgs, ... }: {
    packages = [
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.remanager
    ];

    persistence.directories = [
      ".config/reManager"
      ".local/share/io.scottlabs.reManager"
    ];
  };
}
