# HyprNix

Declarative NixOS module to configure Hyprland, including Hypr tools,
display managers and advanced customization options.

By: 0x7A6B2E63.

## Flake Install

```nix
inputs = {
  nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
  nixpkgs-unstable.url = "github:nixos/nixpkgs-unstable";
  hyprnix.url = "git+https://codeberg.org/kleindotc/hyprnix";  # or your own fork.
};

outputs = { self, nixpkgs, nixpkgs-unstable, hyprnix, ... }: {
  nixosConfigurations.your-host = nixosSystem {
    modules = [
      ./configuration.nix
      hyprnix.nixosModules.hyprnix
      # an recommended overlay.
      {
        nixpkgs.overlays = [
          (_: prev: {
            unstable = import nixpkgs-unstable {
              inherit system;
              inherit (prev) config;
            };
          })
        ];
      }
    ];
  };
};
```

### Example config

```nix
{
  hyprnix = {
    enable = true;

    g = {
      hy = {
        # ...
      }; # hyprland configuration.
      dm = {
        # ...
      }; # display manager configuration.
    };

    profiles = {
      laptop = {
        hy = {
          tools = {
            hyprshutdown.enable = true;
            hypridle.enable = true;
            # ...
          };
          plugins = {
            enable = true; # enables installation of plugins packages and HYPR_PLUGIN_DIR
            packages = [ "hyprbars" "hyprfocus" "hyprgrass" ]; # attrsNames pkgs.hyprlandPlugins;
            extra = [ ]; # extern derivation (e.g: via flakes or custom hyprland plugins)
            # we recommend consult: https://github.com/hyprwm/hyprland-plugins/
          };
        };
        dm = {
          sddm = { };
          ly = { };
          lemurs = { };
          # ...
        };
      };
      desktop = {
        # ...
      };
    };

    profile = "laptop"; # "" -> use global | "laptop" -> use profiles.${profile}

    extraPackages = [ ];
  };
}
```

---

License: AGPL-3.0-or-later.
