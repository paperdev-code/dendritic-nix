{ inputs, ... }:
{
  modules.programs.tack.nixos = _: {
    imports = [ inputs.tack.nixosModules.default ];

    # [reference](https://docs.manic.systems/tack/obtaining.html)
    disabledModules = [ "programs/tack.nix" ];

    programs.tack.enable = true;
  };
}
