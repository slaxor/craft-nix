{
  pkgs,
  self,
  apps,
  desktops,
}:

let
  inherit (pkgs) lib;
  system = pkgs.stdenv.hostPlatform.system;

  homeManagerStub = {
    options = {
      assertions = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
      };
      home.packages = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
      };
      xdg.mimeApps = {
        enable = lib.mkEnableOption "mimeapps.list";
        defaultApplications = lib.mkOption {
          type = lib.types.attrsOf (lib.types.listOf lib.types.str);
          default = { };
        };
      };
    };
  };

  configWith =
    app: settings:
    (lib.evalModules {
      modules = [
        homeManagerStub
        self.homeModules.${app}
        { programs.${app} = settings; }
      ];
      specialArgs = { inherit pkgs; };
    }).config;

  packageNames = config: map lib.getName config.home.packages;
  failedAssertions = config: map (a: a.message) (builtins.filter (a: !a.assertion) config.assertions);

  hmExpectations =
    app:
    let
      inherit (desktops.${app}) displayName desktopId desktopDir;
      disabled = configWith app { };
      installed = configWith app { enable = true; };
      mime = "${app}/does-not-exist";
      typo = configWith app {
        enable = true;
        defaultFor = [ mime ];
      };
      supported =
        (lib.evalModules {
          modules = [
            homeManagerStub
            self.homeModules.${app}
          ];
          specialArgs = { inherit pkgs; };
        }).options.programs.${app}.defaultFor.example;
      chosen = configWith app {
        enable = true;
        defaultFor = supported;
      };
      declaresTypes = lib.hasInfix "\nMimeType=" (
        builtins.readFile "${desktopDir}/${desktopId}"
      );
    in
    {
      "desktop entry ${desktopId} exists" =
        builtins.pathExists "${desktopDir}/${desktopId}";
      "disabled installs nothing" = disabled.home.packages == [ ];
      "enable installs ${app}" = packageNames installed == [ app ];
      "enable alone leaves mimeapps alone" =
        !installed.xdg.mimeApps.enable && installed.xdg.mimeApps.defaultApplications == { };
      "supported types pass the assertion" = failedAssertions chosen == [ ];
      "an unsupported type fails the assertion by name" =
        failedAssertions typo == [ "programs.${app}.defaultFor: ${displayName} doesn't open ${mime}" ];
    }
    // (
      if declaresTypes then
        {
          "defaultFor maps exactly the listed types" =
            supported != [ ]
            && chosen.xdg.mimeApps.enable
            && chosen.xdg.mimeApps.defaultApplications == lib.genAttrs supported (_: [ desktopId ]);
        }
      else
        {
          "no MimeType= in the desktop entry, so defaultFor offers no types" = supported == [ ];
        }
    );

  packageExpectations =
    app: spec:
    let
      package = self.packages.${system}.${app};
      build = package.passthru.unwrapped;
    in
    {
      "compiles apart from its packaging" = build.pname == "${app}-unwrapped";
      "has its vendor hash in nix/cargo-vendor-hashes.nix (nix build .#${app}.unwrapped.cargoDeps prints it)" =
        build.vendorKey == null || (import ./cargo-vendor-hashes.nix) ? ${build.vendorKey};
      "pins itself to its own version for craft-update" =
        package.passthru.versionChoice == { apps.${app}.Pinned = package.version; };
      "patched only where craft-update's pins can't reach" =
        map baseNameOf (build.patches or [ ])
        == lib.optional (app == "photocraft") "photocraft-updates-managed-externally.patch";
      "builds bundled C libraries like upstream's releases" = build.dontCargoUseSystemLibs or false;
    }
    // lib.optionalAttrs (app == "pdfcraft" || spec.i18n or false) {
      "built with the pinned translations" =
        (build.CRAFT_I18N_REQUIRED or null) == "1"
        && lib.hasInfix "craft-i18n-" (build.CRAFT_I18N_DIR or "");
    }
    // lib.optionalAttrs (app != "pdfcraft" && spec.fonts or true) {
      "built with the release's craft-fonts" =
        (build.CRAFT_FONTS_REQUIRED or null) == "1"
        && lib.hasInfix "craft-fonts-" (build.CRAFT_FONTS_DIR or "");
    };

  checkThat =
    name: expected:
    let
      failed = lib.attrNames (lib.filterAttrs (_: ok: !ok) expected);
    in
    assert lib.assertMsg (failed == [ ]) "${name}: failed: ${lib.concatStringsSep ", " failed}";
    pkgs.runCommand "${name}-check" { } "touch $out";
in
{
  package-solidcraft = checkThat "package-solidcraft" (
    let
      package = self.packages.${system}.solidcraft;
    in
    {
      "is upstream's build, unmodified (its brand licence)" = (package.patches or [ ]) == [ ];
      "has no SOLIDCRAFT_VERSION, so it never checks for updates" = !(package ? SOLIDCRAFT_VERSION);
    }
  );
  package-fieldcraft = checkThat "package-fieldcraft" (
    let
      package = self.packages.${system}.fieldcraft;
    in
    {
      "carries the update patch" =
        lib.last (map baseNameOf package.patches) == "fieldcraft-updates-managed-externally.patch";
      "built with FIELDCRAFT_UPDATES_MANAGED_EXTERNALLY" =
        (package.FIELDCRAFT_UPDATES_MANAGED_EXTERNALLY or null) == "1";
      "has no FIELDCRAFT_POSTHOG_KEY, so it sends no usage data" = !(package ? FIELDCRAFT_POSTHOG_KEY);
    }
  );
}
// lib.mapAttrs' (app: _: lib.nameValuePair "hm-${app}" (checkThat "hm-${app}" (hmExpectations app))) desktops
// lib.mapAttrs' (
  app: spec: lib.nameValuePair "package-${app}" (checkThat "package-${app}" (packageExpectations app spec))
) apps
