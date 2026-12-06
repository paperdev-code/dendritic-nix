{ inputs, lib, ... }:
{
  topLevel.lib = import ../lib {
    inherit inputs lib;
  };
}
