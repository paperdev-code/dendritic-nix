{
  inputs.dendritic.url = "github:paperdev-code/dendritic?ref=main";
  inputs.dendritic.inputs.nixpkgs.follows = "nixpkgs";
  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.xz";
  inputs.preservation.url = ./vendor/preservation/module.nix;
  inputs.preservation.flake = false;
  inputs.systems.url = ./systems.nix;
  inputs.systems.flake = false;
  inputs.tack.url = "github:manic-systems/tack?ref=v2.0.0";

  outputs =
    inputs:
    let
      finalInputs = (import ./.tack) { overrides = inputs; };
    in
    inputs.dendritic.lib.mkFlake ./modules finalInputs;
}
