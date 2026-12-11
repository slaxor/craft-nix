# Lays out one git source for cargo: its vendored crates sit at their paths inside a mirror of the
# repository, so a crate reaching outside its directory (../../src, ../look) finds what it finds in
# the repository. Prints the directory, relative to the output, that cargo reads as the source.
# usage: vendor-git-source.sh <repository> <vendored crates> <output>
set -eu
repo=$1 vendored=$2 out=$3

package_name() {
    awk '/^\[package\]/ { p = 1; next } /^\[/ { p = 0 } p && /^name *=/ { gsub(/.*= *"|".*/, ""); print; exit }' "$1"
}

path_in_repo() {
    find "$repo" -name Cargo.toml -not -path '*/target/*' | while read -r manifest; do
        if [ "$(package_name "$manifest")" = "$1" ]; then
            dirname "${manifest#"$repo"/}"
            break
        fi
    done
}

link_all_but() {
    for entry in "$1"/* "$1"/.[!.]*; do
        [ -e "$entry" ] || continue
        [ "${entry##*/}" = "$2" ] || ln -s "$entry" "$3/"
    done
}

crates=$(for crate in "$vendored"/*/; do
    crate=${crate%/}
    [ -f "$crate/Cargo.toml" ] || continue
    printf '%s %s\n' "$(path_in_repo "$(package_name "$crate/Cargo.toml")")" "$crate"
done)

paths=$(printf '%s\n' "$crates" | cut -d' ' -f1)
parents=$(printf '%s\n' "$paths" | while read -r path; do dirname "$path"; done | sort -u)
if [ "$(printf '%s\n' "$parents" | wc -l)" -ne 1 ] || printf '%s\n' "$paths" | grep -qxE '|\.'; then
    mkdir -p "$out"
    printf '%s\n' "$crates" | while read -r _ crate; do ln -s "$crate" "$out/"; done
    echo .
    exit 0
fi

parent=$parents
level=.
mkdir -p "$out"
for step in $(printf '%s' "$parent" | tr '/' ' '); do
    [ "$step" = . ] && break
    link_all_but "$repo/$level" "$step" "$out/$level"
    level=$level/$step
    mkdir -p "$out/$level"
done

crate_dirs=$(printf '%s\n' "$crates" | while read -r path _; do basename "$path"; done)
for entry in "$repo/$level"/* "$repo/$level"/.[!.]*; do
    [ -e "$entry" ] || continue
    name=${entry##*/}
    if printf '%s\n' "$crate_dirs" | grep -qx "$name"; then
        continue
    elif [ -f "$entry/Cargo.toml" ]; then
        mkdir "$out/$level/$name"
        link_all_but "$entry" Cargo.toml "$out/$level/$name"
    else
        ln -s "$entry" "$out/$level/"
    fi
done
printf '%s\n' "$crates" | while read -r path crate; do ln -s "$crate" "$out/$level/$(basename "$path")"; done
echo "$level"
