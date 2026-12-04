{
  lib,
  buildFHSEnv,
  callPackage,
  makeDesktopItem,
  runtimeShell,
  runCommand,
  libfaketime,
  pkgsi686Linux,
  # Component options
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
  unwrapped ? callPackage ./quartus.nix { 
    inherit supportedDevices withQuesta withDSPBuilder withRiscFree 
            withHelp withProgrammer withEmbedded withEdaSimlib withEdaCdclib
            withFlexlm withPTA localTar;
  },
  extraProfile ? "",
}:

let
  desktopItem = makeDesktopItem {
    name = "quartus-prime-pro";
    exec = "quartus";
    icon = "quartus";
    desktopName = "Quartus Prime Pro";
    genericName = "Quartus Prime Pro Edition";
    categories = [ "Development" ];
  };
in
buildFHSEnv rec {
  pname = "quartus-prime-pro";
  inherit (unwrapped) version;

  targetPkgs = pkgs: with pkgs; [
    # ld-lsb compatibility (from quartus-lite)
    (runCommand "ld-lsb-compat" { } (
      ''
        mkdir -p "$out/lib"
        ln -sr "${glibc}/lib/ld-linux-x86-64.so.2" "$out/lib/ld-lsb-x86-64.so.3"
      ''
      + lib.optionalString withQuesta ''
        ln -sr "${pkgsi686Linux.glibc}/lib/ld-linux.so.2" "$out/lib/ld-lsb.so.3"
      ''
    ))
    # quartus requirements (from quartus-lite)
    glib
    libice
    libsm
    libxau
    libxdmcp
    libxscrnsaver
    libudev0-shim
    bzip2
    brotli
    expat
    dbus
    # qsys requirements
    libxtst
    libxi
    dejavu_fonts
    gnumake
  ];

  # Support 32-bit executables for simulator
  multiArch = withQuesta;

  multiPkgs = pkgs: with pkgs;
    let
      freetype = pkgs.freetype.override { inherit libpng; };
      fontconfig = pkgs.fontconfig.override { inherit freetype; };
      libxft = pkgs.libxft.override { inherit freetype fontconfig; };
    in
    [
      # questa requirements
      libxml2
      ncurses5
      unixodbc
      libxft
      # common requirements
      freetype
      fontconfig
      libx11
      libxext
      libxrender
      libxcrypt-legacy
    ];

  extraInstallCommands = ''
    mkdir -p $out/share/applications $out/share/icons/hicolor/64x64/apps
    ln -s ${desktopItem}/share/applications/* $out/share/applications
    ln -s ${unwrapped}/quartus/adm/quartusii.png $out/share/icons/hicolor/64x64/apps/quartus.png

    progs_to_wrap=(
      "${unwrapped}"/quartus/bin/*
      "${unwrapped}"/quartus/sopc_builder/bin/qsys-{generate,edit,script}
    )
    
    ${lib.optionalString withQuesta ''
      progs_to_wrap+=(
        "${unwrapped}"/questa_fse/bin/*
        "${unwrapped}"/questa_fse/linux_x86_64/lmutil
      )
    ''}

    wrapper=$out/bin/${pname}
    progs_wrapped=()
    for prog in ''${progs_to_wrap[@]}; do
        [ -e "$prog" ] || continue
        relname="''${prog#"${unwrapped}/"}"
        bname="$(basename "$relname")"
        wrapped="$out/$relname"
        progs_wrapped+=("$wrapped")
        mkdir -p "$(dirname "$wrapped")"
        echo "#!${runtimeShell}" >> "$wrapped"
        NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK=1
        case "$relname" in
            questa_fse/*)
                echo "export NIXPKGS_IS_QUESTA_WRAPPER=1" >> "$wrapped"
                NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK=0
                ;;
        esac
        # Programs that hang/break with fixed clock
        case "$bname" in
            jtagd|quartus_pgm|quartus)
                NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK=0
                ;;
        esac
        echo "export NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK=$NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK" >> "$wrapped"
        echo "exec $wrapper $prog \"\$@\"" >> "$wrapped"
    done

    cd $out
    chmod +x ''${progs_wrapped[@]}
    # Link into $out/bin so executables are on $PATH
    ln --symbolic --relative --target-directory ./bin ''${progs_wrapped[@]}
  '';

  profile = ''
    # LD_PRELOAD fixes licensing issues in containerized environments
    # https://community.intel.com/t5/Intel-FPGA-Software-Installation/Running-Quartus-Prime-Standard-on-WSL-crashes-in-libudev-so/m-p/1189032
    if [ "$NIXPKGS_IS_QUESTA_WRAPPER" != 1 ]; then
        export LD_PRELOAD=''${LD_PRELOAD:+$LD_PRELOAD:}/usr/lib/libudev.so.0
    fi

    # SOURCE_DATE_EPOCH for reproducible builds
    if [ -n "$SOURCE_DATE_EPOCH" ] && [ "$NIXPKGS_QUARTUS_REPRODUCIBLE_BUILD" = 1 ] && [ "$NIXPKGS_QUARTUS_THIS_PROG_SUPPORTS_FIXED_CLOCK" = 1 ]; then
        export LD_LIBRARY_PATH="${lib.makeLibraryPath [
          libfaketime
          pkgsi686Linux.libfaketime
        ]}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
        export LD_PRELOAD=libfaketime.so.1''${LD_PRELOAD:+:$LD_PRELOAD}
        export FAKETIME_FMT="%s"
        export FAKETIME="$SOURCE_DATE_EPOCH"
    fi
  ''
  + extraProfile;

  # Run wrappers directly instead of via bash
  runScript = "";

  passthru = {
    inherit unwrapped;
  };

  inherit (unwrapped) meta;
}
