{ lib, pkgs, ... }:
let
  inherit (import ../utils { inherit lib pkgs; }) mkConfigOptions;
  inherit (import ../tools { inherit lib pkgs; }) mkToolsOptions;
  inherit (import ../dm { inherit lib pkgs; }) mkDmOptions;

  tools = mkToolsOptions;
  dm = mkDmOptions;

  session = lib.mkOption {
    type = lib.types.submodule {
      options = {
        uwsm = {
          enable = lib.mkEnableOption "launching Hyprland with the Universal Wayland Session Manager.";
          package = lib.mkPackageOption pkgs "uwsm" { };
        };
        portal = {
          package = lib.mkPackageOption pkgs "xdg-desktop-portal-hyprland" { };
        };
        xwayland = {
          enable = lib.mkEnableOption "Enable XWayland for support X11 programs in Wayland.";
          package = lib.mkPackageOption pkgs "xwayland" { };
        };
      };
    };
    default = { };
    defaultText = lib.literalExpression "{ }";
    description = "Session infrastructure (uwsm, portal, xwayland).";
  };

  plugins = lib.mkOption {
    type = lib.types.submodule {
      options = {
        enable = lib.mkEnableOption "Enable Hyprland Plugins";
        packages = lib.mkOption {
          type = lib.types.listOf (lib.types.enum (lib.attrNames pkgs.hyprlandPlugins));
          default = [ ];
          defaultText = lib.literalExpression "[ ]";
          description = ''
            List of Hyprland plugins to install.
            This will create a `symlinkJoin` and set `HYPR_PLUGIN_DIR` automatically.
          '';
          example = lib.literalExpression "with pkgs.hyprlandPlugins; [ hyprbars ];";
        };
        extra = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          defaultText = lib.literalExpression "[ ]";
          description = ''
            List of Extra plugin packages to install.
            Use this with `plugin.packages`.

            We recommend consult [`github:hyprwm/hyprland-plugins`](https://github.com/hyprwm/hyprland-plugins)

          '';
        };
      };
    };
    default = { };
    defaultText = lib.literalExpression "{ }";
    description = "Plugins module for Hyprland.";
  };

  entry = lib.mkOption {
    type = lib.types.addCheck lib.types.str (
      e:
      e != ""
      && !(lib.hasPrefix "/" e)
      && !(lib.elem ".." (lib.splitString "/" e))
      && !(lib.hasInfix "\\" e)
      && !(lib.hasInfix "\n" e)
      && !(lib.hasInfix "\r" e)
      && !(lib.hasInfix "\t" e)
    );
    default = "hyprland.lua";
    defaultText = lib.literalExpression "hyprland.lua";
    description = ''
      If for some reason you want rename the entry file
      of your hyprland configuration.

      "hyprland.lua" by default, but you can named whatever
      you want.

      e.g: load, manager, yourmom, ...
    '';
    example = lib.literalExpression "yourmom.lua";
  };

  config = mkConfigOptions {
    description = "Hyprland configuration module.";
    pathExample = lib.literalExpression "./hyprconf";
    rawExample = lib.literalExpression ''
      hl.config({
        general = {
          gaps_in = 5,
          gaps_out = 20,
        },
      })
    '';
    disableFile = true;
    extraOpts = { inherit entry; };
  };
in
{
  mkHyOptions = lib.mkOption {
    type = lib.types.submodule {
      options = {
        hy = lib.mkOption {
          type = lib.types.submodule {
            options = {
              package = lib.mkPackageOption pkgs "hyprland" { };
              inherit
                session
                tools
                plugins
                config
                ;
            };
          };
          default = { };
          defaultText = lib.literalExpression "{ }";
          description = "Hyprland submodule options.";
        };
        inherit
          dm
          ;
      };
    };
    default = { };
    defaultText = lib.literalExpression "{ }";
    description = "Hyprland submodule options.";
  };
}
