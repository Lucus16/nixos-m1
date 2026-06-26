{
  config,
  pkgs,
  lib,
  ...
}:

let
  firmwareFromAsahiDir = path:
    pkgs.stdenv.mkDerivation {
      name = "asahi-peripheral-firmware";

      nativeBuildInputs = [
        config.hardware.asahi.pkgs.asahi-fwextract
        pkgs.cpio
      ];

      buildCommand = ''
        mkdir extracted
        asahi-fwextract ${path} extracted
        mkdir -p $out/lib/firmware
        cat extracted/firmware.cpio | cpio -id --quiet --no-absolute-filenames
        mv vendorfw/* $out/lib/firmware
      '';
    };

  firmwareFromVendorfwDir = path:
    pkgs.stdenv.mkDerivation {
      name = "asahi-peripheral-firmware";

      nativeBuildInputs = [
        pkgs.cpio
      ];

      buildCommand = ''
        mkdir -p $out/lib/firmware
        cat ${path}/firmware.cpio | cpio -id --quiet --no-absolute-filenames
        mv vendorfw/* $out/lib/firmware
      '';
    };

  firmwareFromDir = path:
    if builtins.pathExists (path + "/firmware.cpio") then
      firmwareFromVendorfwDir path
    else if builtins.pathExists (path + "/all_firmware.tar.gz") then
      firmwareFromAsahiDir path
    else null;

in {
  config = lib.mkIf config.hardware.asahi.enable {
    assertions = lib.mkIf config.hardware.asahi.extractPeripheralFirmware [
      {
        assertion = config.hardware.asahi.peripheralFirmwareDirectory != null;
        message = ''
          Asahi peripheral firmware extraction is enabled but the firmware
          location appears incorrect.
        '';
      }
    ];

    hardware.firmware =
      lib.mkIf
        config.hardware.asahi.extractPeripheralFirmware
        [ (firmwareFromDir config.hardware.asahi.peripheralFirmwareDirectory) ];
  };

  options.hardware.asahi = {
    extractPeripheralFirmware = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Automatically extract the non-free non-redistributable peripheral
        firmware necessary for features like Wi-Fi.
      '';
    };

    peripheralFirmwareDirectory = lib.mkOption {
      type = lib.types.nullOr lib.types.path;

      default = lib.findFirst (path: firmwareFromDir path != null) null [
        # modern path when the system is operating normally
        /boot/vendorfw
        # legacy path when the system is operating normally
        /boot/asahi
        # modern path when the system is mounted in the installer
        /mnt/boot/vendorfw
        # legacy path when the system is mounted in the installer
        /mnt/boot/asahi
      ];

      description = ''
        Path to the directory containing the non-free non-redistributable
        peripheral firmware necessary for features like Wi-Fi. Ordinarily, this
        will automatically point to the appropriate location on the ESP. Flake
        users and those interested in maximum purity will want to copy those
        files elsewhere and specify this manually.

        Run the official Asahi Linux installer on your macOS partition for an
        option to write the most up-to-date firmware files to /boot/vendorfw.
      '';
    };
  };
}
