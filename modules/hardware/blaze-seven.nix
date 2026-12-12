{ ... }:
{
  modules.hardware.blaze-seven.nixos =
    { pkgs, ... }:
    let
      disableFingerprintPort = pkgs.writeShellScript "disable-blaze7-fingerprint-port" ''
        for port in /sys/bus/usb/devices/usb*/[0-9]*-0:1.0/usb*-port*; do
          [ -e "$port/device/idVendor" ] || continue
          if [ "$(cat "$port/device/idVendor")" = "2808" ] && [ "$(cat "$port/device/idProduct")" = "c652" ]; then
            echo 1 > "$port/disable"
          fi
        done
      '';
    in
    {
      # The unused FocalTech reader resets every few seconds. Deauthorizing it
      # does not stop the resets, so disable the root-hub port it sits on.
      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="2808", ATTR{idProduct}=="c652", ATTR{authorized}="0"
        ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="2808", ATTR{idProduct}=="c652", RUN+="${disableFingerprintPort}"
      '';
    };
}
