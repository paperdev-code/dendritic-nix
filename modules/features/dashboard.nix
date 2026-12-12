{
  config,
  inputs,
  lib,
  ...
}:
{
  modules.dashboard.nixos =
    this@{ pkgs, ... }:
    let
      cfg = this.config.services.dashboard;

      dashboardSession = pkgs.writeShellApplication {
        name = "dashboard-session";

        runtimeInputs = [ pkgs.coreutils ];

        text = ''
          export XDG_CONFIG_HOME=/etc/dashboard

          delay=2
          while :; do
            if ${this.config.programs.umbriel.package}/bin/start-umbriel; then
              delay=2
            else
              delay=$((delay * 2))
              [ "$delay" -gt 60 ] && delay=60
            fi

            sleep "$delay"
          done
        '';
      };

      dashboardIdle = pkgs.writeShellApplication {
        name = "dashboard-idle";

        runtimeInputs = [ pkgs.swayidle ];

        text = ''
          exec swayidle -w \
            timeout ${toString (cfg.blankMinutes * 60)} \
            '${this.config.programs.umbriel.package}/bin/umbriel msg dpms-off' \
            resume '${this.config.programs.umbriel.package}/bin/umbriel msg dpms-on'
        '';
      };
    in
    {
      imports = [
        config.modules.services.dashboard.nixos
        inputs.umbriel.nixosModules.default
      ];

      programs.umbriel.enable = true;

      services.greetd = {
        enable = true;
        restart = true;

        settings = {
          terminal.vt = 1;

          # greetd's default session runs without authentication, just like a
          # greeter, but uses the dashboard user. The wrapper keeps Umbriel
          # running and restarts it when it exits.
          default_session = {
            user = "dashboard";
            command = "${dashboardSession}/bin/dashboard-session";
          };
        };
      };

      systemd.services.greetd = {
        environment = {
          XDG_SESSION_DESKTOP = "Umbriel";
          XDG_SESSION_TYPE = "wayland";
        };

        # `services.greetd.restart` maps to Restart=on-success, which does not
        # recover from a failed initial session or a daemon crash.
        serviceConfig = {
          Restart = lib.mkForce "always";
          RestartSec = 2;
        };
      };

      systemd.user.services.dashboard-idle = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];

        serviceConfig = {
          ExecStart = "${dashboardIdle}/bin/dashboard-idle";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };

      boot.kernelModules = [ "amdgpu" ];

      environment.systemPackages = [
        dashboardIdle
        dashboardSession
      ];
    };
}
