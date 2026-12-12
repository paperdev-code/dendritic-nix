{
  inputs,
  paths,
  lib,
  ...
}:
let
  inherit (lib)
    filter
    functionArgs
    genAttrs
    getName
    intersectAttrs
    mkMerge
    mkOption
    types
    ;
  allSystems = import inputs.systems;
  eachSystem = genAttrs allSystems;
  packagePaths = inputs.dendritic.lib.listNixFilesRecursive (paths.root "packages");

  toAttrs = map (package: {
    ${getName package} = package;
  });

  pkgs = genAttrs allSystems (system: inputs.nixpkgs.legacyPackages.${system});

  unfreePkgs = eachSystem (
    system:
    import inputs.nixpkgs {
      inherit system;
      config.allowUnfree = true;
    }
  );

  packageInputOverrides = eachSystem (_: {
    # override packages used as inputs of derivations in ../packages/
    # for ex.
    # foo = inputs.stable.legacyPackages.${system}.foo-with-mitigations;
  });

  callPackage =
    pkgs: path:
    let
      packageInputs = intersectAttrs (functionArgs (
        import path
      )) packageInputOverrides.${pkgs.stdenv.hostPlatform.system};
    in
    pkgs.callPackage path packageInputs;

  allPackages =
    pred: pkgs:
    packagePaths
    |> map (callPackage pkgs)
    |> filter pred
    |> toAttrs
    |> mkMerge;

  isPackage = package: builtins.isAttrs package && (package.type or null) == "derivation";
  isBuilder = package: builtins.isAttrs package && package ? __functor;
  isFree = package: isPackage package && (package.meta.license.free or false);
  isUnfree = package: isPackage package && !(package.meta.license.free or false);
in
{
  options.topLevel.legacyPackages = mkOption {
    type = with types; lazyAttrsOf attrs;
  };

  config = {
    topLevel.packages = eachSystem (system: allPackages isFree pkgs.${system});

    topLevel.unfreePackages = eachSystem (system: allPackages isUnfree unfreePkgs.${system});

    topLevel.legacyPackages = eachSystem (system: allPackages isBuilder pkgs.${system});
  };
}
