update-apps:
    nix flake update $(nix eval --raw .#lib.srcInputs)
    nix flake check

update-app app:
    nix flake update {{ app }}-src

update-base:
    nix flake update nixpkgs rust-overlay

check:
    nix flake check

