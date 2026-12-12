set default-list := true

build host="":
  nixos-rebuild build --flake path:.#{{host}}

sign key path="./result":
  nix store sign --key-file {{key}} --recursive {{path}}

copy-to target path="./result" ssh-opts="-p 2288":
  NIX_SSHOPTS="{{ssh-opts}}" nix-copy-closure --to {{target}} {{path}}

deploy host key target="" ssh-opts="-p 2288":
  #!/usr/bin/env bash
  set -euo pipefail
  target="{{target}}"
  [ -n "$target" ] || target="$USER@{{host}}"
  just build {{host}}
  just sign {{key}}
  just copy-to "$target" result "{{ssh-opts}}"
  store_path=$(readlink -f result)
  ssh {{ssh-opts}} -t "$target" "doas nixos-rebuild switch --store-path $store_path"
