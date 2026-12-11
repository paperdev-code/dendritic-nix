{ inputs, lib, ... }:
let
  inherit (lib)
    filter
    genAttrs
    mkDefault
    mkForce
    mkIf
    mkOption
    intersectAttrs
    types
    ;

  pathType = types.either types.str (
    types.submodule {
      options = {
        path = mkOption {
          type = types.str;
        };

        readonly = mkOption {
          type = types.bool;
          default = true;
        };
      };
    }
  );

  normalizePathType =
    entry:
    if builtins.isString entry then
      {
        path = entry;
        readonly = true;
      }
    else
      entry;

  serviceModule =
    pkgs:
    this@{ name, ... }:
    let
      cfg = this.config.hardening;

      directories = map normalizePathType cfg.directories;
      files = map normalizePathType cfg.files;

      commonStorePathAttrs = genAttrs [
        "ExecStart"
        "ExecStartPre"
        "ExecStartPost"
        "ExecStop"
        "ExecStopPost"
        "ExecReload"
        "EnvironmentFile"
        "WorkingDirectory"
      ] (_: null);

      # this is a trick to get strings containing nix store paths into the closure.
      # otherwise, every package would need to go through `extraPackages` explicitly.
      systemdContext =
        this.config.serviceConfig
        |> intersectAttrs commonStorePathAttrs
        |> builtins.toJSON
        |> pkgs.writeText "systemd-context";

      mkPlaceholder = entry: {
        path = entry.path;
        source = null;
      };

      image = inputs.self.legacyPackages.${pkgs.stdenv.hostPlatform.system}.root-image {
        name = "hardened-${name}";
        compression = "zstd";
        extraPackages = this.config.path ++ [ systemdContext ];
        extraDirectories = map (entry: entry.path) directories;
        extraFiles = map mkPlaceholder files;
      };

      allPaths = directories ++ files;
      readonlyPaths = map (entry: entry.path) (filter (entry: entry.readonly) allPaths);
      writablePaths = map (entry: entry.path) (filter (entry: !entry.readonly) allPaths);
    in
    {
      options.hardening = mkOption {
        type = types.submodule {
          options = {
            enable = mkOption {
              type = types.bool;
              default = false;
            };

            directories = mkOption {
              type = types.listOf pathType;
              default = [ ];
              apply = map normalizePathType;
            };

            files = mkOption {
              type = types.listOf pathType;
              default = [ ];
              apply = map normalizePathType;
            };
          };
        };
        default = { };
      };

      config = mkIf cfg.enable {
        # [reference](https://www.youtube.com/watch?v=sqhojVPr7xM)
        serviceConfig = {
          RootImage = image;
          MountAPIVFS = mkDefault false;
          BindReadOnlyPaths = readonlyPaths;
          BindPaths = writablePaths;
          BindLogSockets = mkDefault true;
          ProtectSystem = mkForce "strict";
          ProtectHome = mkForce true;
          PrivateTmp = mkForce true;
          PrivateUsers = mkForce true;
          PrivateDevices = mkForce true;
          PrivateNetwork = mkDefault true;
          IPAddressDeny = mkDefault "any";
          IPAddressAllow = mkDefault [ ];
          DynamicUser = mkDefault true;
          RemoveIPC = mkForce true;
          RuntimeDirectoryMode = mkDefault "0750";
          StateDirectoryMode = mkDefault "0750";
          CacheDirectoryMode = mkDefault "0750";
          LogsDirectoryMode = mkDefault "0750";
          ConfigurationDirectoryMode = mkDefault "0750";
          ProtectClock = mkForce true;
          ProtectControlGroups = mkForce true;
          ProtectHostname = mkForce true;
          ProtectKernelLogs = mkForce true;
          ProtectKernelModules = mkForce true;
          ProtectKernelTunables = mkForce true;
          ProtectProc = mkForce "invisible";
          SystemCallFilter = mkDefault [ "@system-service" ];
          SystemCallErrorNumber = mkDefault "EPERM";
          MemoryDenyWriteExecute = mkDefault true;
          CapabilityBoundingSet = mkForce [ "" ];
          LockPersonality = mkForce true;
          NoNewPrivileges = mkForce true;
          RestrictAddressFamilies = mkDefault [
            "AF_UNIX"
            "AF_INET"
            "AF_INET6"
          ];
          RestrictNamespaces = mkForce true;
          RestrictRealtime = mkDefault true;
          RestrictSUIDSGID = mkForce true;
          SystemCallArchitectures = mkDefault "native";
          UMask = mkDefault "0077";
          KeyringMode = mkForce "private";
          KillMode = mkForce "control-group";
        };
      };
    };
in
{
  modules.services.hardening.nixos =
    { pkgs, ... }:
    {
      options.systemd.services = mkOption {
        type = with types; attrsOf (submodule (serviceModule pkgs));
      };
    };
}
