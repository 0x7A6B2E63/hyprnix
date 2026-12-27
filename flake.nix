{
  description = "HyprNix - A declarative NixOS module to configure Hyprland, including Hypr tools, display managers and advanced customization options.";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs =
    { self, ... }@inputs:
    {
      nixosModules = {
        hyprnix = import ./module;
        default = self.nixosModules.hyprnix;
      };

      formatter = builtins.mapAttrs (_: pkgs: pkgs.nixfmt) inputs.nixpkgs.legacyPackages;
    };
}
