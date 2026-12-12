{
  inputs.dendritic.url = "github:paperdev-code/dendritic?ref=main";
  inputs.dendritic.inputs.nixpkgs.follows = "nixpkgs";
  inputs.disko.url = "github:nix-community/disko?ref=master";
  inputs.disko.inputs.nixpkgs.follows = "nixpkgs";
  inputs.hjem.url = "github:paperdev-code/hjem";
  inputs.hjem.inputs.nixpkgs.follows = "nixpkgs";
  inputs.llm-agents.url = "github:numtide/llm-agents.nix";
  inputs.llm-agents.inputs.nixpkgs.follows = "nixpkgs";
  inputs.llm-agents.inputs.systems.follows = "systems";
  inputs.luciole.url = "github:noctalia-dev/luciole?ref=v1.1.0";
  inputs.luciole.inputs.nixpkgs.follows = "nixpkgs";
  inputs.minecraft.url = "github:infinidoge/nix-minecraft?ref=master";
  inputs.minecraft.flake = false;
  inputs.nix.url = "github:NixOS/nix?ref=master";
  inputs.nix.flake = false;
  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.xz";
  inputs.noctalia.url = "github:noctalia-dev/noctalia?ref=v5.7.0";
  inputs.noctalia.inputs.nixpkgs.follows = "nixpkgs";
  inputs.noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter?ref=v1.7.2";
  inputs.noctalia-greeter.inputs.nixpkgs.follows = "nixpkgs";
  inputs.preservation.url = ./vendor/preservation/module.nix;
  inputs.preservation.flake = false;
  inputs.systems.url = ./systems.nix;
  inputs.systems.flake = false;
  inputs.umbriel.url = "github:noctalia-dev/umbriel?ref=v1.0.0";
  inputs.umbriel.inputs.nixpkgs.follows = "nixpkgs";

  outputs = inputs@{ dendritic, ... }: dendritic.lib.mkFlake ./modules inputs;
}
