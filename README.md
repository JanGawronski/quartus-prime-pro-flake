# Quartus Prime Pro for NixOS

Intel Quartus Prime Pro Edition packaged for NixOS with full configuration options.

## Quick Start

### Minimal Installation (Quartus + Agilex 3)

```nix
{
  inputs.quartus.url = "github:jangawronski/quartus-prime-pro-flake";
  
  outputs = { nixpkgs, quartus, ... }: {
    nixosConfigurations.computer = nixpkgs.lib.nixosSystem {
      modules = [
        quartus.nixosModules.default
        {
          programs.quartus.enable = true;
        }
      ];
    };
  };
}
```

Then rebuild:
```bash
sudo nixos-rebuild switch
```

## Configuration Options

### Device Support

Choose which FPGA families to support:

```nix
programs.quartus = {
  enable = true;
  supportedDevices = [
    "Agilex 3"   # Default
    "Agilex 5"   # Optional
    "Agilex 7"   # Optional
  ];
};
```

### Optional Components

Enable additional tools and features:

```nix
programs.quartus = {
  enable = true;
  
  # Simulation
  withQuesta = true;            # Questa simulator
  
  # Development tools
  withDSPBuilder = true;        # DSP Builder
  withRiscFree = true;          # Ashling RiscFree IDE for RISC-V
  withEmbedded = true;          # Quartus Prime Embedded Edition
  
  # Documentation & utilities
  withHelp = true;              # Offline help files
  withProgrammer = true;        # Standalone programmer tools
  
  # EDA integration
  withEdaSimlib = true;         # EDA simulation libraries
  withEdaCdclib = true;         # Synopsys Spyglass CDC libraries
};
```

### Full Configuration Example

```nix
programs.quartus = {
  enable = true;
  
  # All Agilex devices
  supportedDevices = [ "Agilex 3" "Agilex 5" "Agilex 7" ];
  
  # With simulator and development tools
  withQuesta = true;
  withDSPBuilder = true;
  withHelp = true;
  withProgrammer = true;
};
```

## Available Commands

After installation, all Quartus tools are available system-wide:

```bash
quartus              # Quartus Prime GUI
quartus_sh           # Quartus shell (command-line interface)
quartus_map          # Analysis & Synthesis
quartus_fit          # Fitter (Place & Route)
quartus_asm          # Assembler (generates programming files)
quartus_sta          # Timing Analyzer
quartus_pgm          # Programmer
quartus_cpf          # Convert Programming File
qsys-edit            # Platform Designer (formerly Qsys)
qsys-generate        # Platform Designer generator

# If withQuesta = true:
vsim                 # Questa simulator
vlog                 # Verilog compiler
vcom                 # VHDL compiler
```

## USB Blaster Support

USB Blaster cables are automatically configured with udev rules:

- **USB Blaster**: `09fb:6001`, `09fb:6002`, `09fb:6003`
- **USB Blaster II**: `09fb:6010`, `09fb:6810`
- **USB Blaster III**: `09fb:6022`

## License

This Nix packaging code is released into the public domain under the [Unlicense](LICENSE).

**Note:** Intel Quartus Prime Pro software itself is proprietary and subject to Intel's license terms. This repository only provides the Nix packaging infrastructure.
