update-apps:
    nix flake update $(nix eval --raw .#lib.srcInputs)
    nix flake check

update-app app:
    nix flake update {{ app }}-src

update-base:
    nix flake update nixpkgs rust-overlay

check:
    nix flake check


troublemakers:
    git fetch -q origin
    git log origin/master --format=%s --grep='^Hold back: ' | cut -d' ' -f3- | tr ' ' '\n' | sort | uniq -c | sort -rn
