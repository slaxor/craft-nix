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
        cargoDeps =
          let
            pkgs = inputs.fieldcraft-src.inputs.nixpkgs.legacyPackages.${system};
          in
          import ./vendor-cargo-lock.nix {
            inherit (pkgs) lib runCommand;
            inherit (pkgs.rustPlatform) importCargoLock;
          } "${inputs.fieldcraft-src}/Cargo.lock";
      });
  };
}
