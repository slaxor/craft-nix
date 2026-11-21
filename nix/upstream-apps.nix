inputs: {
  solidcraft = {
    displayName = "SolidCraft";
    description = "Parametric 3D CAD";
    desktopId = "io.tangencylabs.solidcraft.desktop";
    desktopDir = "${inputs.solidcraft}/assets/platforms/linux";
    package = system: inputs.solidcraft.packages.${system}.solidcraft;
  };
  fieldcraft = {
    displayName = "FieldCraft";
    description = "Finite element analysis (CAE) for SolidCraft parts";
    desktopId = "io.github.tangencylabs.fieldcraft.desktop";
    desktopDir = "${inputs.fieldcraft}/packaging/linux";
    package =
      system:
      inputs.fieldcraft.packages.${system}.fieldcraft.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../patches/fieldcraft-updates-managed-externally.patch ];
        FIELDCRAFT_UPDATES_MANAGED_EXTERNALLY = "1";
      });
  };
}
