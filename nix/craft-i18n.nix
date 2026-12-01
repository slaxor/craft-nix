{ lib }:

src:

let
  rev = lib.fileContents "${src}/craft-i18n.rev";
in
builtins.fetchGit {
  name = "craft-i18n-${rev}";
  url = "https://github.com/storytold/craft-i18n";
  inherit rev;
  shallow = true;
}
