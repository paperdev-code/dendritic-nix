{
  modules.programs.bottles.hjem = { pkgs, ... }: {
    packages = [
      (pkgs.bottles.override {
        removeWarningPopup = true;
      })
    ];

    persistence.directories = [
      ".local/share/bottles"
    ];
  };
}
