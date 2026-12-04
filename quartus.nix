{
  stdenv,
  lib,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  unstick,
  unzip,
  # Component selection
  withQuesta ? false,
  withDSPBuilder ? false,
  withRiscFree ? false,
  withHelp ? false,
  withProgrammer ? false,
  withEmbedded ? false,
  withEdaSimlib ? false,
  withEdaCdclib ? false,
  withFlexlm ? false,
  withPTA ? false,
  supportedDevices ? [ "Agilex 3" ],
  localTar ? null,
}:

let
  version = "25.3.1.100";

  # All available device families
  deviceIds = {
    "Agilex 3" = "agilex3";
    "Agilex 5" = "agilex5";
    "Agilex 7" = "agilex7";
  };

  supportedDeviceIds =
    assert lib.assertMsg (lib.all (name: lib.hasAttr name deviceIds) supportedDevices)
      "Supported devices are: ${lib.concatStringsSep ", " (lib.attrNames deviceIds)}";
    lib.listToAttrs (map (name: { inherit name; value = deviceIds.${name}; }) supportedDevices);

  unsupportedDeviceIds = lib.removeAttrs deviceIds (lib.attrNames supportedDeviceIds);

  download = { name, sha256 }: fetchurl {
    inherit name sha256;
    url = "https://downloads.intel.com/akdlm/software/acdsinst/25.3.1/100/ib_installers/${name}";
  };

  # Main Quartus installer
  mainInstaller = if localTar == null then download {
    name = "QuartusProSetup-${version}-linux.run";
    sha256 = "sha256-MrRJE7LrHrHv87ECz/M7BsW6KjUukxTHcBW611uLSOY=";
  } else null;

  # Optional installers (only download if enabled)
  questaInstaller = if localTar == null then download {
    name = "QuestaSetup-${version}-linux.run";
    sha256 = "sha256-SD/Q7OCHdeB/nGD+GBB3L33ib3LPfsbnNK3jlHnD8so=";
  } else null;

  flexlmInstaller = if localTar == null then download {
    name = "FlexlmSetup-${version}-linux.run";
    sha256 = "sha256-rCWRsTw0pTqbJow0K4KGhdubnTNKF/hc0qC+pTwRqeI=";
  } else null;

  ptaInstaller = if localTar == null then download {
    name = "pta-${version}-linux.run";
    sha256 = "sha256-s1ny0mISQpuvS6vISnR/F+P0yjg5NoJfCW25WGYVQrg=";
  } else null;

  # Required Quartus component files
  quartusPart2 = if localTar == null then download {
    name = "QuartusProSetup-part2-${version}-linux.qdz";
    sha256 = "sha256-tgTWh3GY/V386uSdhz5MuO9szLGAqbK5puureeYoT4Q=";
  } else null;

  # Device support files
  agilexCommon = if localTar == null then download {
    name = "agilex_common-${version}.qdz";
    sha256 = "sha256-zOq+GI9pzB3Jk9tNWGxxqK2OB1nqvwKnwLq2q+h1w0o=";
  } else null;

  componentHashes = {
    "agilex3" = "sha256-T20HtA1ya/7/VqbklSorSegmQ1sm/JK70rWz++SyFLY=";
    "agilex5" = "sha256-rDrXcRi+YQamY4CU/3yi8PLyBKJ9EvTi+x15jbcYJgE=";
    "agilex7" = "sha256-bLRdRPcdjLfnqtFpaJr8Jz6icko8niHgjjSr/D6V/rQ=";
  };

  deviceComponents = if localTar == null then map (id: download {
    name = "${id}-${version}.qdz";
    sha256 = lib.getAttr id componentHashes;
  }) (lib.attrValues supportedDeviceIds) else [];

  # All components to copy
  allComponents = if localTar == null then [ quartusPart2 agilexCommon ] ++ deviceComponents else [];

in
stdenv.mkDerivation {
  inherit version;
  pname = "quartus-prime-pro-unwrapped";
  src = if localTar == null then null else builtins.path {
    path = localTar;
    name = builtins.baseNameOf localTar;
  };

  nativeBuildInputs = [ autoPatchelfHook makeWrapper unstick unzip ];
  dontUnpack = true;

  buildCommand =
    let
      copyInstaller = installer: ''
        cp ${installer} $TEMP/${installer.name}
        chmod u+w,+x $TEMP/${installer.name}
        patchelf --interpreter $(cat $NIX_CC/nix-support/dynamic-linker) $TEMP/${installer.name}
      '';
      copyComponent = component: "cp ${component} $TEMP/${component.name}";
      
      # Components to disable in the installer
      disabledComponents = [
        "quartus_update"
      ]
      ++ (lib.optional (!withQuesta) "questa_fse")
      ++ (lib.optional (!withHelp) "quartus_help")
      ++ (lib.optional (!withDSPBuilder) "dsp_builder")
      ++ (lib.optional (!withRiscFree) "riscfree")
      ++ (lib.optional (!withEdaSimlib) "eda_simlib")
      ++ (lib.optional (!withEdaCdclib) "eda_cdclib")
      ++ (lib.attrValues unsupportedDeviceIds);
    in
    ''
      ${lib.optionalString (localTar != null) ''
        echo "Extracting local Quartus installer archive..."
        tar -xf "$src" -C $TEMP

        chmod u+w,+x $TEMP/components/QuartusProSetup-${version}-linux.run
        patchelf --interpreter $(cat $NIX_CC/nix-support/dynamic-linker) $TEMP/components/QuartusProSetup-${version}-linux.run

        cp $TEMP/components/QuartusProSetup-part2-${version}-linux.qdz $TEMP/
        cp $TEMP/components/agilex_common-${version}.qdz $TEMP/
        ${lib.concatMapStringsSep "\n" (id:
          "cp $TEMP/components/${id}-${version}.qdz $TEMP/"
        ) (lib.attrValues supportedDeviceIds)}
        ${lib.optionalString withQuesta ''
          cp $TEMP/components/QuestaSetup-${version}-linux.run $TEMP/
          chmod u+w,+x $TEMP/QuestaSetup-${version}-linux.run
          patchelf --interpreter $(cat $NIX_CC/nix-support/dynamic-linker) $TEMP/QuestaSetup-${version}-linux.run
        ''}

        unstick $TEMP/components/QuartusProSetup-${version}-linux.run \
          --disable-components ${lib.concatStringsSep "," disabledComponents} \
          --mode unattended \
          --installdir $out \
          --accept_eula 1

          sed -i 's/--run_default_mode_op/--run_default_mode_op --parallel=off/g' \
            $out/quartus/common/tcl/internal/flow/ipgenerate_task.tcl \
            $out/quartus/common/tcl/internal/flow/dni_ipgenerate_task.tcl \
            $out/quartus/common/tcl/internal/flow/ds_ipgenerate_task.tcl

          sed -i 's/set parallel 1/set parallel 0/' \
            $out/quartus/common/tcl/internal/ipg/ipg_default_script.tcl

          sed -i 's/::ipg::create_qsys_generation_report \$all_generation_info \$revision_name/# Disabled: broken IPG reporting database integration/' \
            $out/quartus/common/tcl/internal/ipg/ipg_default_script.tcl
      ''}
      ${lib.optionalString (localTar == null) ''
      echo "Setting up Quartus Pro ${version} installer..."
      echo "Device support: ${lib.concatStringsSep ", " supportedDevices}"
      ${lib.optionalString withQuesta "echo 'Including Questa simulator'"}
      ${lib.optionalString withDSPBuilder "echo 'Including DSP Builder'"}
      ${lib.optionalString withRiscFree "echo 'Including RiscFree IDE'"}
      ${lib.optionalString withHelp "echo 'Including Help files'"}
      ${lib.optionalString withProgrammer "echo 'Including Programmer tools'"}
      ${lib.optionalString withPTA "echo 'Including Power Thermal Analyzer'"}
      
      # Copy and patch the main installer
      ${copyInstaller mainInstaller}
      ${lib.optionalString withQuesta (copyInstaller questaInstaller)}
      
      # Copy component files (no patching needed)
      ${lib.concatMapStringsSep "\n" copyComponent allComponents}

      echo "Running Quartus installer in unattended mode..."
      unstick $TEMP/${mainInstaller.name} \
        --disable-components ${lib.concatStringsSep "," disabledComponents} \
        --mode unattended \
        --installdir $out \
        --accept_eula 1
      ''}

      echo "Cleaning up installation..."
      rm -rf $out/uninstall $out/logs
    '';

  meta = with lib; {
    pname = "quartus-prime-pro";
    homepage = "https://www.intel.com/content/www/us/en/products/details/fpga/development-tools/quartus-prime.html";
    description = "Intel Quartus Prime Pro Edition ${version} - FPGA design and simulation software";
    longDescription = ''
      Intel Quartus Prime Pro Edition is a comprehensive FPGA design software
      supporting the latest Intel Agilex FPGA families. Includes synthesis,
      place and route, timing analysis, and programming tools.
    '';
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    license = licenses.unfree;  # Quartus software itself is proprietary
    platforms = [ "x86_64-linux" ];
    maintainers = [ ];
  };
}
