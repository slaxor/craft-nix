inputs: {
  solidcraft = {
    displayName = "SolidCraft";
    description = "Parametric 3D CAD";
    desktopId = "io.tangencylabs.solidcraft.desktop";
    desktopDir = "${inputs.solidcraft-src}/assets/platforms/linux";
    package = system: inputs.solidcraft-src.packages.${system}.solidcraft;
  };
  fieldcraft = {
    displayName = "FieldCraft";
    description = "Finite element analysis (CAE) for SolidCraft parts";
    desktopId = "io.github.tangencylabs.fieldcraft.desktop";
    desktopDir = "${inputs.fieldcraft-src}/packaging/linux";
    package =
      system:
      inputs.fieldcraft-src.packages.${system}.fieldcraft.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../patches/fieldcraft-updates-managed-externally.patch ];
        FIELDCRAFT_UPDATES_MANAGED_EXTERNALLY = "1";
        preBuild = (old.preBuild or "") + ''
          vendor="$NIX_BUILD_TOP/cargo-vendor-dir"
          chmod u+w "$vendor"
          for crate in "$vendor"/solidcraft-*-[0-9]*; do
            folder=$(basename "$crate" | sed -E 's/^solidcraft-//; s/-[0-9][^-]*$//')
            mkdir -p "$vendor/$folder"
            for entry in "$crate"/*; do
              [ "''${entry##*/}" = Cargo.toml ] || ln -sfn "$entry" "$vendor/$folder/"
            done
          done
        '';
      });
  };
}
