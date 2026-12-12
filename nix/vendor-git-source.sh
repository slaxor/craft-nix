# shellcheck shell=bash
# Lays out one git source for cargo: its vendored crates sit at their paths inside a mirror of the
# repository, so a crate reaching outside its directory (../../src, ../look, ../../Cargo.lock) finds
# what it finds in the repository. Prints the directory, relative to the output, that cargo reads
# as the source.
# usage: vendor-git-source.sh <repository> <vendored crates> <output>
set -euo pipefail

package_name() {
  awk '/^\[package\]/ { p = 1; next } /^\[/ { p = 0 } p && /^name *=/ { gsub(/.*= *"|".*/, ""); print; exit }' "${1}"
}

path_in_repo() {
  local manifest
  while read -r manifest; do
    if [[ "$(package_name "${manifest}")" == "${2}" ]]; then
      dirname "${manifest#"${1}"/}"
      return
    fi
  done < <(find "${1}" -name Cargo.toml -not -path '*/target/*')
  echo '?'
}

link_all_but() {
  local entry
  for entry in "${1}"/* "${1}"/.[!.]*; do
    [[ -e "${entry}" ]] || continue
    [[ "${entry##*/}" == "${2}" ]] || ln -s "${entry}" "${3}/"
  done
}

lay_out_flat() {
  local out=${1} path crate
  mkdir -p "${out}"
  while read -r path crate; do
    ln -s "${crate}" "${out}/"
  done <<<"${2}"
  echo .
}

lay_out_mirrored() {
  local repo=${1} out=${2} crates=${3} parent=${4} level=. step entry name path crate crate_dirs
  local -a steps
  IFS=/ read -r -a steps <<<"${parent}"
  mkdir -p "${out}"
  for step in "${steps[@]}"; do
    link_all_but "${repo}/${level}" "${step}" "${out}/${level}"
    level=${level}/${step}
    mkdir -p "${out}/${level}"
  done

  crate_dirs=$(while read -r path _; do basename "${path}"; done <<<"${crates}")
  for entry in "${repo}/${level}"/* "${repo}/${level}"/.[!.]*; do
    [[ -e "${entry}" ]] || continue
    name=${entry##*/}
    if grep -qxF "${name}" <<<"${crate_dirs}"; then
      continue
    elif [[ -f "${entry}/Cargo.toml" ]]; then
      mkdir "${out}/${level}/${name}"
      link_all_but "${entry}" Cargo.toml "${out}/${level}/${name}"
    else
      ln -s "${entry}" "${out}/${level}/"
    fi
  done

  while read -r path crate; do
    ln -s "${crate}" "${out}/${level}/$(basename "${path}")"
  done <<<"${crates}"
  echo "${level}"
}

main() {
  local repo=${1} vendored=${2} out=${3} crate crates paths parents path
  crates=$(for crate in "${vendored}"/*/; do
    crate=${crate%/}
    [[ -f "${crate}/Cargo.toml" ]] || continue
    printf '%s %s\n' "$(path_in_repo "${repo}" "$(package_name "${crate}/Cargo.toml")")" "${crate}"
  done)
  paths=$(cut -d' ' -f1 <<<"${crates}")
  parents=$(while read -r path; do dirname "${path}"; done <<<"${paths}" | sort -u)

  if [[ "$(wc -l <<<"${parents}")" -ne 1 ]] || grep -qxE '[.?]' <<<"${paths}"; then
    lay_out_flat "${out}" "${crates}"
  else
    lay_out_mirrored "${repo}" "${out}" "${crates}" "${parents}"
  fi
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
  main "$@"
fi
