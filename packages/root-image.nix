{
  lib,
  writeText,
  closureInfo,
  runCommand,
  bash,
  coreutils,
  squashfs-tools,
  cacert,
}:
let
  inherit (lib) concatStringsSep;

  newlines = concatStringsSep "\n";

  emptyFile = writeText "imageroot-empty" "";

  fileSource = f: if f.source != null then f.source else emptyFile;

  caFiles = [
    {
      path = "/etc/ssl/certs/ca-bundle.crt";
      source = "${cacert}/etc/ssl/certs/ca-bundle.crt";
    }
  ];

  builder =
    {
      name,
      basePackages ? [
        bash
        coreutils
        cacert
      ],
      extraPackages ? [ ],
      baseFiles ? caFiles,
      extraFiles ? [ ],
      baseDirectories ? [
        "/nix/store"
      ],
      extraDirectories ? [ ],
      baseSymlinks ? [
        {
          from = "/etc/ssl/certs/ca-bundle.crt";
          to = "/etc/ssl/certs/ca-certificates.crt";
        }
      ],
      extraSymlinks ? [ ],
      users ? [
        "root:x:0:0:root:/root:/bin/sh"
        "nobody:x:65534:65534:nobody:/:/sbin/nologin"
      ],
      groups ? [
        "root:x:0:"
        "nogroup:x:65534:"
      ],
      compression ? "zstd",
    }:
    let
      packages = basePackages ++ extraPackages;
      directories = baseDirectories ++ extraDirectories;
      files = baseFiles ++ extraFiles;
      symlinks = baseSymlinks ++ extraSymlinks;

      createDirectories = directories |> map (d: "mkdir -p root${d}") |> newlines;
      createFiles = files |> map (f: "install -D -m 0644 ${fileSource f} root${f.path}") |> newlines;
      createSymlinks = symlinks |> map (s: "ln -s ${s.from} root${s.to}") |> newlines;

      closure = closureInfo { rootPaths = packages; };
    in
    runCommand "${name}-root.squashfs"
      {
        nativeBuildInputs = [
          coreutils
          squashfs-tools
        ];
      }
      ''
        ${createDirectories}
        ${createFiles}
        ${createSymlinks}

        xargs -r cp -a -t root/nix/store < ${closure}/store-paths

        cat > root/etc/passwd <<EOF
        ${concatStringsSep "\n" users}
        EOF

        cat > root/etc/group <<EOF
        ${concatStringsSep "\n" groups}
        EOF

        mksquashfs root "$out" \
          -noappend \
          -all-root \
          -comp ${compression}
      '';
in
{
  name = "root-image";
  __functor = _: builder;
}
