{
  description = "Intel Quartus Prime Pro Edition";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { 
        inherit system; 
        config.allowUnfree = true;
      };
      lib = pkgs.lib;

      # Build quartus with default options
      quartus-prime-pro = pkgs.callPackage ./package.nix {
        withQuesta = false;
        supportedDevices = [ "Agilex 3" ];
      };

    in {
      packages.${system} = {
        default = quartus-prime-pro;
        quartus = quartus-prime-pro;
        
        # Variant with Questa simulator
        quartus-with-questa = pkgs.callPackage ./package.nix {
          withQuesta = true;
          supportedDevices = [ "Agilex 3" ];
        };

        # Just the unwrapped installation
        quartus-unwrapped = pkgs.callPackage ./quartus.nix {
          withQuesta = false;
          supportedDevices = [ "Agilex 3" ];
        };
      };

      apps.${system}.default = {
        type = "app";
        program = "${quartus-prime-pro}/bin/quartus";
      };

      # NixOS module
      nixosModules.default = { config, lib, pkgs, ... }: 
        let
          cfg = config.programs.quartus;
        in {
          options.programs.quartus = {
            enable = lib.mkEnableOption "Intel Quartus Prime Pro Edition";
            
            package = lib.mkOption {
              type = lib.types.package;
              default = self.packages.${pkgs.system}.default;
              description = "Quartus package to use";
            };

            # Component options
            withQuesta = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include Questa simulator";
            };

            withDSPBuilder = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include DSP Builder";
            };

            withRiscFree = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include Ashling RiscFree IDE";
            };

            withHelp = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include offline help files";
            };

            withProgrammer = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include standalone programmer tools";
            };

            withEmbedded = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include Quartus Prime Embedded Edition";
            };

            withEdaSimlib = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include EDA simulation libraries";
            };

            withEdaCdclib = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include EDA CDC libraries for Synopsys Spyglass";
            };

            withFlexlm = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include FlexLM License Daemon";
            };

            withPTA = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Include Power Thermal Analyzer (PTA)";
            };

            supportedDevices = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ "Agilex 3" ];
              example = [ "Agilex 3" "Agilex 5" "Agilex 7" ];
              description = "FPGA device families to support";
            };
          };

          config = lib.mkIf cfg.enable {
            # Build package with user's configuration
            environment.systemPackages = [ 
              (pkgs.callPackage ./package.nix {
                inherit (cfg) withQuesta withDSPBuilder withRiscFree withHelp 
                              withProgrammer withEmbedded withEdaSimlib withEdaCdclib
                              withFlexlm withPTA supportedDevices;
              })
            ];
            
            # USB Blaster udev rules for FPGA programming
            services.udev.extraRules = ''
              # Intel USB Blaster
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6001", MODE="0666"
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6002", MODE="0666"
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6003", MODE="0666"
              
              # Intel USB Blaster II
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6010", MODE="0666"
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6810", MODE="0666"
              
              # Intel USB Blaster III
              SUBSYSTEM=="usb", ATTR{idVendor}=="09fb", ATTR{idProduct}=="6022", MODE="0666"
            '';
          };
        };
    };
}
