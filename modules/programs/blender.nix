{
  modules.programs.blender.hjem = { pkgs, ... }: {
    packages = [ pkgs.blender ];

    persistence.directories = [
      ".config/blender"
    ];
  };
}
