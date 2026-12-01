{
  lib,
  runCommand,
  importCargoLock,
}:

lockFile:

let
  lock = lib.importTOML lockFile;
  fetched = builtins.filter (p: p ? source) lock.package;
  isGit = p: lib.hasPrefix "git+" p.source;

  lockOf =
    packages:
    "version = ${toString (lock.version or 3)}\n"
    + lib.concatMapStrings (p: ''

      [[package]]
      name = "${p.name}"
      version = "${p.version}"
      source = "${p.source}"
      ${lib.optionalString (p ? checksum) ''checksum = "${p.checksum}"''}
    '') packages;

  vendor =
    packages:
    importCargoLock {
      lockFileContents = lockOf packages;
      allowBuiltinFetchGit = true;
    };

  registry = vendor (builtins.filter (p: !isGit p) fetched);

  gitSources = lib.imap0 (
    i: source:
    let
      parts = builtins.match ''git\+([^?#]+)(\?(rev|tag|branch)=([^#]*))?#.*'' source;
      reference = builtins.elemAt parts 2;
    in
    {
      dir = "git-${toString i}";
      url = builtins.head parts;
      pin = lib.optionalString (reference != null) ''
        ${reference} = "${builtins.replaceStrings [ "%2F" ] [ "/" ] (builtins.elemAt parts 3)}"'';
      vendored = vendor (builtins.filter (p: p.source == source) fetched);
    }
  ) (lib.unique (map (p: p.source) (builtins.filter isGit fetched)));

  sourceConfig = g: ''

    [source.${g.dir}]
    git = "${g.url}"
    ${g.pin}
    replace-with = "vendored-${g.dir}"

    [source.vendored-${g.dir}]
    directory = "@vendor@/${g.dir}"
  '';
in
runCommand "cargo-vendor-${builtins.substring 0 12 (builtins.hashFile "sha256" lockFile)}"
  {
    passthru = { inherit lockFile; };
    config = ''
      [source.crates-io]
      replace-with = "vendored-registry"

      [source.vendored-registry]
      directory = "@vendor@/registry"
    ''
    + lib.concatMapStrings sourceConfig gitSources;
  }
  ''
    mkdir -p $out/.cargo
    ln -s ${lockFile} $out/Cargo.lock
    ln -s ${registry} $out/registry
    ${lib.concatMapStrings (g: "ln -s ${g.vendored} $out/${g.dir}\n") gitSources}
    printf '%s' "$config" > $out/.cargo/config.toml
  ''
