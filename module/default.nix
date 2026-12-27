{
  lib,
  pkgs,
  config,
  ...
}:
let
  cfg = config.hyprnix;

  inherit (import ./hy { inherit lib pkgs; }) mkHyOptions;
  inherit (import ./utils { inherit lib pkgs; }) hyToolsWithCfg;
  # Current Profile Attrs.
  p =
    if cfg.profile == "" then
      cfg.g
    else
      assert lib.assertMsg (lib.hasAttr cfg.profile cfg.profiles)
        "Profile '${cfg.profile}' not defined in hyprnix.profiles.";
      (lib.getAttr cfg.profile cfg.profiles);

  hyConfigPkg =
    let
      hyInstallConfig =
        let
          inherit (p.hy.config) path raw;
          hasPath = path != null;
          hasRaw = raw != null && raw != "";
        in
        {
          path = hasPath;
          raw = hasRaw;
          fallback = !hasPath && !hasRaw;
        };
    in
    pkgs.runCommand "hy-config"
      {
        nativeBuildInputs = with pkgs; [
          coreutils
        ];
      }
      ''
        set -euo pipefail
        mkdir -p "$out"

        ${lib.optionalString hyInstallConfig.path ''
          cp -a ${lib.escapeShellArg "${p.hy.config.path}"}/. "$out"
        ''}

        ${lib.optionalString hyInstallConfig.raw ''
          install -m 0644 ${pkgs.writeText p.hy.config.entry cfg.hy.config.raw} \
           "$out/${p.hy.config.entry}"
        ''}

        ${lib.optionalString hyInstallConfig.fallback ''
          install -m 0644 \
            ${../example/hyprland.lua} \
            "$out/${p.hy.config.entry}"
        ''}
      '';

  hyToolsPkg = pkgs.runCommand "hy-tools" { nativeBuildInputs = with pkgs; [ makeWrapper ]; } ''
    set -euo pipefail
    mkdir -p "$out/config" "$out/bin"

    ${lib.concatStringsSep "\n" (
      lib.map (
        n:
        let
          tool = p.hy.tools.${n};
          c = lib.pipe tool.config [
            (
              c:
              if c.file != null then
                c.file
              else if c.raw != null && c.raw != "" then
                pkgs.writeText "${n}.conf" c.raw
              else
                throw "hy-tools: no config source for '${n}'"
            )
          ];
          exe = lib.getExe' tool.package n;
          exeName = lib.baseNameOf exe;
        in
        ''
          if [ ! -x "${exe}" ]; then
            echo "error: expected executable '${exeName}' was not found in ${tool.package}" >&2
            exit 1
          fi

          install -m 0444 ${c} "$out/config/${n}.conf"
          makeWrapper "${exe}" "$out/bin/${exeName}" \
            --add-flags ${lib.escapeShellArg "-c $out/config/${n}.conf"}
        ''
      ) (lib.filter (n: lib.hasAttr n p.hy.tools && p.hy.tools.${n}.enable) hyToolsWithCfg)
    )}
  '';

  hyPluginsPkg =
    let
      pluginsList = (lib.map (n: pkgs.hyprlandPlugins.${n}) p.hy.plugins.packages) ++ p.hy.plugins.extra;
    in
    pkgs.symlinkJoin {
      name = "hy-plugins";
      paths = pluginsList;
    };

  hyLemursPkg =
    let
      inherit (p.dm.lemurs) config variables;
      toml = pkgs.formats.toml { };
    in
    pkgs.runCommand "hy-lemurs" { } ''
      set -euo pipefail
      mkdir -p "$out"

      ${lib.concatStringsSep "\n"
        (lib.mapAttrsToList (
          n: v: ''
            ${lib.optionalString (v.file != null) ''
              cp ${lib.escapeShellArg v.file} "$out/${n}.toml"
            ''}

            ${lib.optionalString (v.raw != null && v.raw != "") ''
              cp ${pkgs.writeText "${n}.toml" v.raw} "$out/${n}.toml"
            ''}

            ${lib.optionalString (v.settings != { }) ''
              cp ${toml.generate "${n}.toml" v.settings} "$out/${n}.toml"
            ''}
          ''
        ))
        {
          inherit
            config
            variables
            ;
        }
      }
    '';

  hySessionName = if p.hy.session.uwsm.enable then "hyprnix-uwsm" else "hyprnix";

  hyLauncher = pkgs.writeShellScript "hy-session-launcher" ''
    exec /run/current-system/sw/bin/start-hyprland -- \
        --config "${hyConfigPkg}/${p.hy.config.entry}" "$@"
  '';

  hySession = pkgs.writeTextFile {
    name = "hyprnix-session";
    destination = "/share/wayland-sessions/${hySessionName}.desktop";
    text = ''
      [Desktop Entry]
      Name=HyprNix
      Comment=Hyprland launched with HyprNix configuration
      Exec=${hyLauncher}
      Type=Application
      DesktopNames=Hyprland
    '';
    derivationArgs.passthru.providedSessions = [ hySessionName ];
  };

  hyUWSMSession = {
    prettyName = "HyprNix";
    comment = "Hyprland managed by UWSM, launched with HyprNix configuration.";
    binPath = "/run/current-system/sw/bin/start-hyprland";
    extraArgs = [
      "--config"
      "${hyConfigPkg}/${p.hy.config.entry}"
    ];
  };

  lemursExecCmd =
    lib.escapeShellArgs [
      "exec"
      (lib.getExe p.dm.lemurs.package)
    ]
    ++
      lib.optionals
        (
          p.dm.lemurs.config.file != null
          || (p.dm.lemurs.config.raw != null && p.dm.lemurs.config.raw != "")
          || p.dm.lemurs.config.settings != { }
        )
        [
          "--config"
          "${hyLemursPkg}/config.toml"
        ]
    ++
      lib.optionals
        (
          p.dm.lemurs.variables.file != null
          || (p.dm.lemurs.variables.raw != null && p.dm.lemurs.variables.raw != "")
          || p.dm.lemurs.variables.settings != { }
        )
        [
          "--variables"
          "${hyLemursPkg}/variables.toml"
        ];

in
{
  options.hyprnix = lib.mkOption {
    type = lib.types.submodule {
      options = {
        enable = lib.mkEnableOption "HyprNix declarative Hyprland configuration";
        g = mkHyOptions;
        profiles = lib.mkOption {
          type = lib.types.attrsOf (lib.types.submodule { options = mkHyOptions; });
          default = { };
          defaultText = lib.literalExpression "{ }";
          description = ''
            Named configuration profiles. Used for multi-host flakes
            and alternate desktop setups.
          '';
          example = lib.literalExpression ''
            {
              laptop = {
                hyprland.xwayland.enable = false;
                tools.hyprlock.enable = true;
              };
              desktop = {
                hyprland.xwayland.enable = true;
                tools.hyprpaper.enable = true;
              };
            }
          '';
        };
        profile = lib.mkOption {
          type = lib.types.str;
          default = "";
          defaultText = lib.literalExpression "\"\"";
          description = ''
            Active profile (\"\" = global configuration).
            Name of the active profile from `hyprnix.profiles`.
          '';
          example = "laptop";
        };
        extraPackages = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          defaultText = lib.literalExpression "[ ]";
          description = ''
            Extra packages for the Hyprland environment (Qt6 modules, helpers, …).
            Added to `environment.systemPackages`.
          '';
          example = lib.literalExpression "[ pkgs.qt6.qtwayland ]";
        };
      };
    };
    default = { };
    defaultText = lib.literalExpression "{ }";
    description = "Hyprnix Module.";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = p.hy.config.path == null || p.hy.config.raw == null || p.hy.config.raw == "";
        message = ''
          Hyprland: `config.path` and `config.raw`
          cannot be defined simultaneously.

          Configuration source:
          ${if cfg.profile != "" then "hyprnix.profiles.${cfg.profile}.hy.config" else "hyprnix.g.hy.config"}

          Choose one configuration source:
          - `config.path`: use an existing configuration directory.
          - `config.raw`: use inline configuration.
          - Neither: use the default Hyprland configuration.
        '';
      }
      {
        assertion =
          lib.count lib.id [
            p.dm.sddm.enable
            p.dm.ly.enable
            p.dm.lemurs.enable
          ] <= 1;
        message = ''
          Hyprnix: there can only be one active display manager.
        '';
      }
    ];

    programs = {
      hyprland = {
        enable = true;
        inherit (p.hy) package;
        portalPackage = p.hy.session.portal.package;
        withUWSM = p.hy.session.uwsm.enable;
        xwayland.enable = p.hy.session.xwayland.enable;
      };
      xwayland = lib.mkIf p.hy.session.xwayland.enable {
        package = lib.mkDefault p.hy.session.xwayland.package;
      };
      uwsm = lib.mkIf p.hy.session.uwsm.enable {
        inherit (p.hy.session.uwsm) package;
        waylandCompositors.hyprnix = hyUWSMSession;
      };
    };

    services.displayManager = {
      defaultSession = lib.mkIf (!p.hy.session.uwsm.enable) (lib.mkDefault hySessionName);
      sessionPackages = lib.mkIf (!p.hy.session.uwsm.enable) [ hySession ];
    }
    // lib.optionalAttrs p.dm.sddm.enable {
      sddm = {
        enable = true;
        package = p.dm.sddm.package;
        theme = lib.mkIf (p.dm.sddm.theme.name != null) p.dm.sddm.theme.name;
        xwayland.enable = lib.mkDefault p.hy.session.xwayland.enable;
        settings.Wayland.SessionLogFile = p.dm.sddm.session-log-file;
      };
    }
    // lib.optionalAttrs p.dm.ly.enable {
      ly = {
        enable = true;
        inherit (p.dm.ly) package;
      };
    }
    // lib.optionalAttrs p.dm.lemurs.enable {
      lemurs = {
        enable = true;
        inherit (p.dm.lemurs) package;
      };
      generic.execCmd = lib.mkForce lemursExecCmd;
    };

    environment = {
      sessionVariables = lib.optionalAttrs p.hy.plugins.enable {
        HYPR_PLUGIN_DIR = "${hyPluginsPkg}";
      };
      systemPackages =
        lib.pipe p.hy.tools [
          (lib.filterAttrs (name: tool: tool.enable && !(lib.elem name hyToolsWithCfg)))
          lib.attrValues
          (lib.map (tool: tool.package))
        ]
        ++ [ hyToolsPkg ]
        ++ lib.optionals p.hy.plugins.enable [ hyPluginsPkg ]
        ++ lib.optionals p.dm.lemurs.enable [ hyLemursPkg ]
        ++ lib.optionals p.dm.sddm.theme.enableThemePackages p.dm.sddm.theme.packages
        ++ cfg.extraPackages;
    };
  };
}
