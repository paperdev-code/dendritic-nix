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
          RootEphemeral = mkForce true;
          MountAPIVFS = mkForce true;
          BindLogSockets = mkDefault true;

          ProtectSystem = mkForce "strict";
          ProtectHome = mkForce true;
          ProtectProc = mkForce "invisible";
          ProcSubset = mkDefault "pid";
          PrivateMounts = mkForce true;
          PrivateTmp = mkForce true;

          ReadWritePaths = mkForce "";
          BindReadOnlyPaths = readonlyPaths;
          BindPaths = writablePaths;
          ExecPaths = mkDefault image.passthru.executableStorePaths;

          RuntimeDirectoryMode = mkDefault "0750";
          StateDirectoryMode = mkDefault "0750";
          CacheDirectoryMode = mkDefault "0750";
          LogsDirectoryMode = mkDefault "0750";
          ConfigurationDirectoryMode = mkDefault "0750";
          UMask = mkDefault "0007";

          PrivateDevices = mkDefault true;
          DeviceAllow = mkDefault "";
          DevicePolicy = mkDefault "closed";

          PrivateNetwork = mkDefault true;
          RestrictAddressFamilies = mkDefault "none";
          IPAddressDeny = mkDefault "any";
          IPAddressAllow = mkDefault "";
          SocketBindDeny = mkForce "any";
          SocketBindAllow = mkDefault "";

          DynamicUser = mkDefault true;
          PrivateUsers = mkForce true;
          PrivateIPC = mkForce true;
          PrivatePIDs = mkForce true;
          RemoveIPC = mkForce true;
          KeyringMode = mkForce "private";

          CapabilityBoundingSet = mkForce "";
          NoNewPrivileges = mkForce true;
          RestrictNamespaces = mkForce true;
          RestrictSUIDSGID = mkForce true;
          RestrictRealtime = mkForce true;
          LockPersonality = mkForce true;

          ProtectClock = mkForce true;
          ProtectHostname = mkForce true;
          ProtectControlGroups = mkForce true;
          ProtectControlGroup = mkForce "strict";
          ProtectKernelLogs = mkForce true;
          ProtectKernelModules = mkForce true;
          ProtectKernelTunables = mkForce true;

          SystemCallArchitectures = mkDefault "native";
          SystemCallFilter = mkDefault [
            "@system-service"
            "~@mount"
            "~@privileged"
          ];
          SystemCallErrorNumber = mkDefault "EPERM";
          MemoryDenyWriteExecute = mkDefault true;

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
