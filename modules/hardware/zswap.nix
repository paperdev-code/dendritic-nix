{
  modules.zswap.nixos = this: {
    boot.zswap = {
      enable = true;
      maxPoolPercent = 35;
      shrinkerEnabled = true;
      compressor = "zstd";
      acceptThresholdPercent = 90;
    };

    # use earlyoom instead of systemd-oomd
    # systemd-oomd kills my nix builds too fast :P
    systemd.oomd.enable = false;

    services.earlyoom = {
      enable = true;
      enableNotifications = true;
    };

    assertions = [
      {
        assertion = this.config.swapDevices != [ ];
        message = "zswap won't work correctly without swap";
      }
    ];
  };
}
