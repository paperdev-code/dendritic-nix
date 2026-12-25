{
  modules.programs.blender.hjem = { pkgs, ... }: {
    packages = [
      (pkgs.blender.withPackages (
        pythonPkgs: with pythonPkgs; [
          # aliceLG dependencies
          pynng
          opencv4
        ]
      ))
    ];

    persistence.directories = [
      ".config/blender"
    ];
  };
}
