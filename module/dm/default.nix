{
  pkgs,
  lib,
  ...
}:
let
  inherit (import ../utils { inherit lib pkgs; }) mkManagedOptions mkConfigOptions;

  tomlSettingsFormat = pkgs.formats.toml { };

  dms = [
    "sddm"
    "ly"
    "lemurs"
  ];

  themeOptions = {
    theme = lib.mkOption {
      type = lib.types.submodule {
        options = {
          name = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            defaultText = lib.literalExpression "null";
            description = ''
              SDDM Theme to use.

              This applies at `services.displayManager.sddm.theme`.
              If you use `qylock`, leave this option empty.
            '';
          };
          enableThemePackages = lib.mkEnableOption "Enable SDDM themes packages." { };
          packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [ ];
            defaultText = lib.literalExpression "[ ]";
            description = "A list of sddm packages to install them in your environment.";
          };

        };
      };
      default = { };
      defaultText = lib.literalExpression "{ }";
      description = "Theme Configuration for SDDM.";
    };
  };

  lemursOptions = {
    config = mkConfigOptions {
      description = "Configuration module for Lemurs.";
      fileExample = lib.literalExpression "./lemurs.toml";
      rawExample = ''
        [background]
        show_background = false
      '';
      disablePath = true;
      extraOpts = {
        settings = lib.mkOption {
          inherit (tomlSettingsFormat) type;
          default = { };
          defaultText = lib.literalExpression "{ }";
          description = ''
            Attribute set serialized automatically to TOML.

            See [lemurs configuration docs](https://github.com/coastalwhite/lemurs/blob/main/extra/config.toml).
          '';
        };
      };
    };
    variables = mkConfigOptions {
      description = "Variables configuration module for lemurs.";
      disablePath = true;
      extraOpts = {
        settings = lib.mkOption {
          inherit (tomlSettingsFormat) type;
          default = { };
          defaultText = lib.literalExpression "{ }";
          description = "Variables for lemurs, serialized automatically to TOML.";
        };
      };
    };
  };
in
{
  mkDmOptions = lib.genAttrs dms (
    name:
    mkManagedOptions {
      inherit name;
      pkgName =
        if name != "sddm" then
          name
        else
          [
            "kdePackages"
            "sddm"
          ];
      extraOptions =
        lib.optionalAttrs (name == "sddm") themeOptions
        // {
          session-log-file = lib.mkOption {
            type = lib.types.str;
            default = ".local/share/sddm/wayland-session.log";
            defaultText = lib.literalExpression ".local/share/sddm/wayland-session.log";
            description = "SDDM wayland session log file path, from `~/`.";
          };
        }
        // lib.optionalAttrs (name == "lemurs") lemursOptions;
    }
  );
}
