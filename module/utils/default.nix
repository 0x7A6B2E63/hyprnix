{ lib, pkgs, ... }:
let

  hyToolsWithCfg = [
    "hyprlock"
    "hypridle"
    "hyprpaper"
    "hyprsunset"
    "hyprlauncher"
    "hyprtoolkit"
    "hyprpolkitagent"
    "hyprland-qt-support"
    "hyprqt6engine"
  ];

  hyToolsWithoutCfg = [
    "hyprshot"
    "hyprpicker"
    "hyprcursor"
    "hyprsysteminfo"
    "hyprshutdown"
    "hyprpwcenter"
  ];

  hyTools = hyToolsWithCfg ++ hyToolsWithoutCfg;

in
{
  inherit hyToolsWithoutCfg hyToolsWithCfg hyTools;

  mkManagedOptions =
    {
      name,
      pkgName ? name,
      description ? "Enable ${name}",
      extraOptions ? { },
      defaultEnable ? false,
    }:
    lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkEnableOption description // {
            default = defaultEnable;
          };
          package = lib.mkPackageOption pkgs pkgName { };
        }
        // extraOptions;
      };
      default = { };
      defaultText = lib.literalExpression "{ }";
      description = "Options for ${name}.";
    };

  mkConfigOptions =
    {
      description,
      pathExample ? "./configuration/dir",
      fileExample ? "file.config",
      rawExample ? "# Write your config here...",
      disablePath ? false,
      disableFile ? false,
      disableRaw ? false,
      extraOpts ? { },
    }:
    let
      mkNullOr =
        type: description: example:
        lib.mkOption {
          type = lib.types.nullOr type;
          default = null;
          defaultText = lib.literalExpression "null";
          inherit description example;
        };

      specs = [
        {
          name = "path";
          type = lib.types.path;
          description = "Path to an existing directory with configuration files";
          example = pathExample;
          disabled = disablePath;
        }
        {
          name = "file";
          type = lib.types.path;
          description = "Path to an existing configuration file.";
          example = fileExample;
          disabled = disableFile;
        }
        {
          name = "raw";
          type = lib.types.lines;
          description = "Inline configuration content.";
          example = rawExample;
          disabled = disableRaw;
        }
      ];
    in
    lib.mkOption {
      type = lib.types.submodule {
        options =
          (lib.pipe specs [
            (lib.filter (s: !s.disabled))
            (lib.map (spec: lib.nameValuePair spec.name (mkNullOr spec.type spec.description spec.example)))
            lib.listToAttrs
          ])
          // lib.optionalAttrs (extraOpts != { }) extraOpts;
      };
      default = { };
      defaultText = lib.literalExpression "{ }";
      inherit description;
    };

}
