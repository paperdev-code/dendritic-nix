{ lib, paths, ... }:
let
  inherit (lib) mkOption types;

  commonSystemdHardening = {
    LockPersonality = true;
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectSystem = "strict";
    ProtectHome = true;
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectControlGroups = true;
    ProtectClock = true;
    ProtectHostname = true;
    RestrictSUIDSGID = true;
    RestrictRealtime = true;
    SystemCallArchitectures = "native";
    UMask = "0077";
  };

  dashboardHardwareModule = this: {
    options = {
      path = mkOption {
        type = types.path;
      };

      id = mkOption {
        type = types.str;
      };

      udevRule = mkOption {
        type = types.str;
        readOnly = true;
      };
    };

    config.udevRule = lib.concatStringsSep ", " [
      "SUBSYSTEM==\"input\""
      "KERNEL==\"event*\""
      "ENV{ID_PATH}==\"${this.config.id}\""
      "GROUP=\"dashboard\""
      "MODE=\"0660\""
    ];
  };
in
{
  modules.services.dashboard.nixos =
    this@{ pkgs, ... }:
    let
      cfg = this.config.services.dashboard;

      brightnessArgs = [
        "--input"
        (toString cfg.hardware.keyboard.path)
        "domain=volume"

        "--copy"
        "key:volumeup:1"
        "key:f13:0"
        "key:f13:1"
        "--copy"
        "key:volumeup:2"
        "key:f14:0"
        "key:f14:1"
        "--copy"
        "key:volumedown:1"
        "key:f15:0"
        "key:f15:1"
        "--copy"
        "key:volumedown:2"
        "key:f16:0"
        "key:f16:1"

        "--hook"
        "key:f13:1"
        "exec-shell=${dashboard}/bin/dashboard brightness 5%+"
        "--hook"
        "key:f14:1"
        "exec-shell=${dashboard}/bin/dashboard brightness 1%+"
        "--hook"
        "key:f15:1"
        "exec-shell=${dashboard}/bin/dashboard brightness 5%-"
        "--hook"
        "key:f16:1"
        "exec-shell=${dashboard}/bin/dashboard brightness 1%-"
      ];

      dashboard = pkgs.writeShellApplication {
        name = "dashboard";
        runtimeInputs = [ pkgs.brightnessctl ];

        text = ''
          msg="''${1:?error: no message}"
          shift

          case "$msg" in
            brightness)
              brightnessctl set "''${1:?error: no brightness value}"
              ;;

            *)
              echo "error: unknown command '$msg'"
              exit 1
              ;;
          esac
        '';
      };

      backlightPermissions = pkgs.writeShellApplication {
        name = "dashboard-backlight-permissions";

        runtimeInputs = [ pkgs.coreutils ];

        text = ''
          chgrp dashboard "/sys/class/backlight/$1/brightness"
          chmod 0660 "/sys/class/backlight/$1/brightness"
        '';
      };

      evsieveArgs = lib.concatMap (line: lib.splitString " " line) [
        "--input ${toString cfg.hardware.gamepad.path} domain=pad grab"

        "--copy abs:hat0x:-1 key:left:1@kb"
        "--copy abs:hat0x:-1..0~ key:left:0@kb"
        "--copy abs:hat0x:1 key:right:1@kb"
        "--copy abs:hat0x:1..~0 key:right:0@kb"
        "--copy abs:hat0y:-1 key:up:1@kb"
        "--copy abs:hat0y:-1..0~ key:up:0@kb"
        "--copy abs:hat0y:1 key:down:1@kb"
        "--copy abs:hat0y:1..~0 key:down:0@kb"

        "--copy btn:south key:enter@kb"
        "--copy btn:east key:esc@kb"
        "--copy btn:north key:tab@kb"
        "--copy btn:west key:leftshift@kb key:tab@kb"

        "--copy btn:tl key:leftmeta@kb key:1@kb"
        "--copy btn:tr key:leftmeta@kb key:2@kb"
        "--copy btn:select key:leftmeta@kb key:leftshift@kb key:tab@kb"
        "--copy btn:start key:leftmeta@kb key:enter@kb"

        "--output @kb name=dashboard-keybinds"
      ];

      execEvsieve = pkgs.writeShellApplication {
        name = "evsieve";

        runtimeInputs = [ pkgs.evsieve ];

        text = ''
          exec evsieve ${lib.escapeShellArgs evsieveArgs}
        '';
      };

      execBrightness = pkgs.writeShellApplication {
        name = "dashboard-brightness";

        runtimeInputs = [ pkgs.evsieve ];

        text = ''
          exec evsieve ${lib.escapeShellArgs brightnessArgs}
        '';
      };

      dashboardSystem = pkgs.writeShellApplication {
        name = "dashboard-system";

        runtimeInputs = [
          pkgs.ghostty
          pkgs.btop
        ];

        text = ''
          exec ${lib.getExe pkgs.ghostty} \
            --class=dev.dashboard.System \
            --gtk-single-instance=false \
            --title=System \
            -e sh -c 'while :; do btop; sleep 1; done'
        '';
      };

      dashboardInfo = pkgs.writeShellApplication {
        name = "dashboard-info";

        runtimeInputs = [
          pkgs.ghostty
          pkgs.fastfetch
        ];

        text = ''
          exec ${lib.getExe pkgs.ghostty} \
            --class=dev.dashboard.Info \
            --gtk-single-instance=false \
            --title=Info \
            -e sh -c 'fastfetch; exec sleep infinity'
        '';
      };

    in
    {
      options.services.dashboard = {
        blankMinutes = mkOption {
          type = types.ints.positive;
          default = 5;
        };

        hardware = {
          keyboard = mkOption {
            type = types.submodule dashboardHardwareModule;
          };

          gamepad = mkOption {
            type = types.submodule dashboardHardwareModule;
          };
        };
      };

      config = {
        environment.etc.dashboard.source = paths.dotfile "dashboard";

        hardware.uinput.enable = true;

        users.groups.dashboard = { };

        users.users.dashboard = {
          isSystemUser = true;
          group = "dashboard";
          extraGroups = [
            "uinput"
            "video"
            "render"
          ];
          home = "/var/lib/dashboard";
          createHome = true;
          shell = pkgs.bash;
        };

        services.udev.extraRules = ''
          ${cfg.hardware.gamepad.udevRule}
          ${cfg.hardware.keyboard.udevRule}
          SUBSYSTEM=="backlight", RUN+="${backlightPermissions}/bin/dashboard-backlight-permissions %k"
        '';

        systemd.services.dashboard-keybinds = {
          wantedBy = [ "multi-user.target" ];
          after = [ "systemd-udev-settle.service" ];

          unitConfig.ConditionPathExists = [
            cfg.hardware.gamepad.path
          ];

          serviceConfig = {
            User = "dashboard";
            Group = "dashboard";
            WorkingDirectory = "/var/empty";

            ExecStart = "${execEvsieve}/bin/evsieve";
            Restart = "always";
            RestartSec = 2;
          }
          // commonSystemdHardening;
        };

        systemd.services.dashboard-brightness = {
          wantedBy = [ "multi-user.target" ];
          after = [ "systemd-udev-settle.service" ];

          unitConfig.ConditionPathExists = [
            cfg.hardware.keyboard.path
          ];

          serviceConfig = {
            User = "dashboard";
            Group = "dashboard";
            WorkingDirectory = "/var/empty";

            ExecStart = "${execBrightness}/bin/dashboard-brightness";
            Restart = "always";
            RestartSec = 2;
          }
          // (removeAttrs commonSystemdHardening [ "ProtectKernelTunables" ]);
        };

        # purely for convenience
        environment.systemPackages = [
          dashboard
          dashboardInfo
          dashboardSystem
          pkgs.btop
          pkgs.brightnessctl
          pkgs.evsieve
          pkgs.fastfetch
          pkgs.ghostty
        ];
      };
    };
}
