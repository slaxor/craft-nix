{
  description = "Nix packages and Home Manager modules for the storytold *Craft apps";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    pdfcraft-src = {
      url = "github:storytold/pdfcraft";
      flake = false;
    };
    vectorcraft-src = {
      url = "github:storytold/vectorcraft";
      flake = false;
    };
    photocraft-src = {
      url = "github:storytold/photocraft";
      flake = false;
    };
    lightcraft-src = {
      url = "github:storytold/lightcraft";
      flake = false;
    };
    soundcraft-src = {
      url = "github:storytold/soundcraft";
      flake = false;
    };
    designcraft-src = {
      url = "github:storytold/designcraft";
      flake = false;
    };
    figcraft-src = {
      url = "github:storytold/figcraft";
      flake = false;
    };
    filmcraft-src = {
      url = "github:storytold/filmcraft";
      flake = false;
    };
    deckcraft-src = {
      url = "github:storytold/deckcraft";
      flake = false;
    };
    solidcraft-src.url = "github:tangency-labs/solidcraft";
    fieldcraft-src.url = "github:tangency-labs/fieldcraft";
    cadcraft-src = {
      url = "github:storytold/cadcraft";
      flake = false;
    };
    wordcraft-src = {
      url = "github:storytold/wordcraft";
      flake = false;
    };
    gridcraft-src = {
      url = "github:storytold/gridcraft";
      flake = false;
    };
    effectcraft-src = {
      url = "github:storytold/effectcraft";
      flake = false;
    };
    materialcraft-src = {
      url = "github:storytold/materialcraft";
      flake = false;
    };
    texturecraft-src = {
      url = "github:storytold/texturecraft";
      flake = false;
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
      ...
    }@inputs:
    let
      inherit (nixpkgs) lib;

      craftApps = import ./nix/apps.nix null;
      upstreamApps = import ./nix/upstream-apps.nix inputs;
      appNames = builtins.attrNames craftApps;
      srcs = lib.genAttrs appNames (app: inputs."${app}-src");

      desktops =
        lib.genAttrs appNames (app: {
          inherit (craftApps.${app}) displayName;
          desktopId = "ai.storyteller.${app}.desktop";
          desktopDir = "${srcs.${app}}/packaging/linux";
        })
        // lib.mapAttrs (_: u: { inherit (u) displayName desktopId desktopDir; }) upstreamApps;

      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems =
        f:
        lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              overlays = [ rust-overlay.overlays.default ];
            }
          )
        );

      packagesFor =
        p:
        let
          toolchain = p.rust-bin.stable.latest.minimal;
          rustPlatform = p.makeRustPlatform {
            cargo = toolchain;
            rustc = toolchain;
          };
          build =
            app: spec:
            if app == "pdfcraft" then
              p.callPackage ./nix/pdfcraft.nix {
                inherit rustPlatform;
                src = srcs.${app};
              }
            else
              p.callPackage ./nix/generic-app.nix { inherit rustPlatform; } (
                spec
                // {
                  inherit app;
                  src = srcs.${app};
                }
              );
        in
        builtins.mapAttrs build (import ./nix/apps.nix p)
        // lib.mapAttrs (_: u: u.package p.stdenv.hostPlatform.system) upstreamApps;

      moduleFor =
        app:
        import ./nix/hm-module.nix ({ inherit self app; } // desktops.${app});
    in
    {
      packages = forAllSystems packagesFor;

      lib.srcInputs = lib.concatStringsSep " " (
        builtins.filter (lib.hasSuffix "-src") (builtins.attrNames inputs)
      );

      overlays.default = final: _prev: packagesFor (final.extend rust-overlay.overlays.default);

      homeModules = lib.mapAttrs (app: _: moduleFor app) desktops // {
        default.imports = map moduleFor (builtins.attrNames desktops);
      };

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            (rust-bin.stable.latest.default.override { extensions = [ "rust-src" ]; })
            cmake
            perl
            pkg-config
            nixfmt
          ];
          buildInputs = with pkgs; [
            alsa-lib
            fontconfig
          ];
          LD_LIBRARY_PATH = lib.makeLibraryPath (
            with pkgs;
            [
              dbus
              fontconfig
              libGL
              libx11
              libxcursor
              libxi
              libxkbcommon
              libxrandr
              vulkan-loader
              wayland
            ]
          );
        };
      });

      checks = forAllSystems (
        pkgs:
        import ./nix/checks.nix {
          inherit pkgs self desktops;
          apps = import ./nix/apps.nix pkgs;
        }
      );
    };
}
