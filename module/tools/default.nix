{ lib, pkgs, ... }:
let
  inherit (import ../utils { inherit lib pkgs; })
    mkManagedOptions
    mkConfigOptions
    hyTools
    hyToolsWithCfg
    ;

in
{
  mkToolsOptions = lib.genAttrs hyTools (
    name:
    let
      description = "Enable ${name} tool module.";
    in
    mkManagedOptions {
      inherit name description;
      extraOptions = lib.optionalAttrs (lib.elem name hyToolsWithCfg) {
        config = mkConfigOptions {
          description = "Configuration for ${name}.";
          disablePath = true;
        };
      };
    }
  );
}
