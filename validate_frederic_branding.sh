#!/usr/bin/env bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${repo_root}"

fail() {
  printf 'Frederic branding validation failed: %s\n' "$*" >&2
  exit 1
}

assert_not_contains() {
  local needle="$1"
  local path="$2"
  local status

  [[ -f "${path}" && -r "${path}" ]] || fail "${path} must be a readable regular file"
  if grep -Fq -- "${needle}" "${path}"; then
    fail "${path} must not contain ${needle}"
  else
    status=$?
    (( status == 1 )) || fail "could not search ${path}"
  fi
}

assert_files_differ() {
  local first="$1"
  local second="$2"
  local status

  [[ -f "${first}" && -r "${first}" ]] || fail "${first} must be a readable regular file"
  [[ -f "${second}" && -r "${second}" ]] || fail "${second} must be a readable regular file"
  if cmp -s "${first}" "${second}"; then
    fail "${first} and ${second} must differ"
  else
    status=$?
    (( status == 1 )) || fail "could not compare ${first} and ${second}"
  fi
}

node <<'NODE'
const fs = require('fs');
const generic = JSON.parse(fs.readFileSync('product.json', 'utf8'));
const frederic = JSON.parse(fs.readFileSync('product.frederic.json', 'utf8'));
const expected = {
  nameShort: 'Frederic',
  nameLong: 'Frederic',
  applicationName: 'frederic',
  dataFolderName: '.frederic',
  sharedDataFolderName: '.frederic-shared',
  urlProtocol: 'frederic',
  serverApplicationName: 'frederic-server',
  serverDataFolderName: '.frederic-server',
  tunnelApplicationName: 'frederic-tunnel',
  darwinBundleIdentifier: 'io.github.mk-murayama.frederic',
  reportIssueUrl: 'https://github.com/mk-murayama/frederic/issues/new',
  requestFeatureUrl: 'https://github.com/mk-murayama/frederic/issues/new',
};

for (const [key, value] of Object.entries(expected)) {
  if (frederic[key] !== value) {
    throw new Error(`product.frederic.json ${key} must be ${value}`);
  }
}

const merge = (...objects) => Object.assign({}, ...objects);
const removeUpdateEndpoints = product => {
  const generated = { ...product };
  delete generated.updateUrl;
  delete generated.downloadUrl;
  return generated;
};
const upstream = { nameShort: 'Code', updateUrl: 'https://update.example', downloadUrl: 'https://download.example' };
const stableMac = removeUpdateEndpoints(merge(upstream, { nameShort: 'VSCodium', applicationName: 'codium' }, generic, frederic));
for (const [key, value] of Object.entries(expected)) {
  if (stableMac[key] !== value) {
    throw new Error(`stable macOS generated product ${key} must be ${value}`);
  }
}
for (const key of ['updateUrl', 'downloadUrl']) {
  if (key in stableMac) {
    throw new Error(`stable macOS generated product must not define ${key}`);
  }
}
for (const key of Object.keys(expected)) {
  if (key in generic) {
    throw new Error(`product.json must not define Frederic-only ${key}`);
  }
}
const linux = merge(upstream, { nameShort: 'VSCodium', applicationName: 'codium' }, generic);
const insider = merge(upstream, { nameShort: 'VSCodium - Insiders', applicationName: 'codium-insiders' }, generic);
if (linux.nameShort !== 'VSCodium' || linux.applicationName !== 'codium') {
  throw new Error('Linux generated product must remain VSCodium');
}
if (insider.nameShort !== 'VSCodium - Insiders' || insider.applicationName !== 'codium-insiders') {
  throw new Error('Insider generated product must remain VSCodium - Insiders');
}
NODE

bash -n utils.sh dev/build.sh prepare_vscode.sh build_cli.sh
bash -c 'unset GLOBAL_DIRNAME APP_NAME_LC; APP_NAME=Frederic VSCODE_QUALITY=stable . ./utils.sh; [[ "${GLOBAL_DIRNAME}" == "frederic" ]]'
bash -c 'unset GLOBAL_DIRNAME APP_NAME_LC; APP_NAME=VSCodium VSCODE_QUALITY=insider . ./utils.sh; [[ "${GLOBAL_DIRNAME}" == "vscodium-insiders" ]]'

grep -Fq 'deletepath "product" "updateUrl"' prepare_vscode.sh
grep -Fq 'deletepath "product" "downloadUrl"' prepare_vscode.sh
grep -Fq 'apply_patch ../patches/00-update-disable.patch.yet' prepare_vscode.sh
assert_not_contains 'mv ../patches/00-update-disable.patch.yet' prepare_vscode.sh
grep -Fq 'unset VSCODE_CLI_UPDATE_ENDPOINT' build_cli.sh
grep -Fq 'unset VSCODE_CLI_DOWNLOAD_ENDPOINT' build_cli.sh
grep -Fq '"${OS_NAME}" == "osx" && "${VSCODE_QUALITY}" == "stable" && "${APP_NAME}" == "Frederic"' prepare_vscode.sh
grep -Fq '../patches/frederic/*.patch' prepare_vscode.sh
grep -Fq 'product.frederic.json' prepare_vscode.sh
grep -Fq 'cp -rp src/frederic/* vscode/' prepare_vscode.sh

grep -Fq "'VSCodium' || 'Frederic'" .github/workflows/ci-build-macos.yml
grep -Fq "'codium-insiders' || 'frederic'" .github/workflows/ci-build-macos.yml
grep -Fq "'VSCodium/vscodium-insiders' || github.repository" .github/workflows/ci-build-macos.yml
grep -Fq "'VSCodium/vscodium' || github.repository" .github/workflows/ci-build-macos.yml
grep -Fq "'VSCodium' || github.repository_owner" .github/workflows/ci-build-macos.yml
grep -Fq "&& 'no' || 'yes'" .github/workflows/ci-build-macos.yml
grep -Fq 'run: ./validate_frederic_branding.sh' .github/workflows/ci-build-macos.yml
grep -Fq 'export APP_NAME="VSCodium"' dev/build.sh
grep -Fq 'export ASSETS_REPOSITORY="VSCodium/vscodium"' dev/build.sh
grep -Fq 'export BINARY_NAME="codium"' dev/build.sh
grep -Fq 'export DISABLE_UPDATE="no"' dev/build.sh
grep -Fq 'export GH_REPO_PATH="VSCodium/vscodium"' dev/build.sh
grep -Fq 'if [[ "${OS_NAME}" == "osx" && "${VSCODE_QUALITY}" == "stable" ]]; then' dev/build.sh

dev_build_environment="$(awk '/^UNAME_ARCH=/{exit} {print}' dev/build.sh)"
env OSTYPE=linux bash -c "${dev_build_environment}
[[ \"\${APP_NAME}\" == 'VSCodium' && \"\${ASSETS_REPOSITORY}\" == 'VSCodium/vscodium' && \"\${BINARY_NAME}\" == 'codium' && \"\${DISABLE_UPDATE}\" == 'no' && \"\${GH_REPO_PATH}\" == 'VSCodium/vscodium' && \"\${ORG_NAME}\" == 'VSCodium' ]]"
env OSTYPE=darwin23 bash -c "${dev_build_environment}
[[ \"\${APP_NAME}\" == 'Frederic' && \"\${ASSETS_REPOSITORY}\" == 'mk-murayama/frederic' && \"\${BINARY_NAME}\" == 'frederic' && \"\${DISABLE_UPDATE}\" == 'yes' && \"\${GH_REPO_PATH}\" == 'mk-murayama/frederic' && \"\${ORG_NAME}\" == 'mk-murayama' ]]"
env OSTYPE=darwin23 bash -c "${dev_build_environment}
[[ \"\${APP_NAME}\" == 'VSCodium' && \"\${ASSETS_REPOSITORY}\" == 'VSCodium/vscodium-insiders' && \"\${BINARY_NAME}\" == 'codium-insiders' && \"\${DISABLE_UPDATE}\" == 'no' && \"\${GH_REPO_PATH}\" == 'VSCodium/vscodium' && \"\${ORG_NAME}\" == 'VSCodium' ]]" -- -i

grep -Fq 'APP_NAME: Frederic' .github/workflows/publish-stable-spearhead.yml
grep -Fq 'BINARY_NAME: frederic' .github/workflows/publish-stable-spearhead.yml
grep -Fq 'DISABLE_UPDATE: yes' .github/workflows/publish-stable-spearhead.yml
grep -Fq 'APP_NAME: Frederic' .github/workflows/publish-stable-macos.yml
grep -Fq 'BINARY_NAME: frederic' .github/workflows/publish-stable-macos.yml
grep -Fq 'DISABLE_UPDATE: yes' .github/workflows/publish-stable-macos.yml

test -f branding/source/frederic-app-icon.svg
test -x branding/generate-icons.mjs
node --check branding/generate-icons.mjs
assert_not_contains "icons', 'stable" branding/generate-icons.mjs
assert_not_contains "src', 'stable" branding/generate-icons.mjs
test -f src/frederic/resources/darwin/code.icns
test -f src/frederic/src/vs/workbench/browser/media/code-icon.svg
grep -Fq 'Generated by branding/generate-icons.mjs' src/frederic/src/vs/workbench/browser/media/code-icon.svg
grep -Fq '#237BFF' src/frederic/src/vs/workbench/browser/media/code-icon.svg
for shared_svg in \
  icons/stable/codium_clt.svg \
  icons/stable/codium_cnl.svg \
  icons/stable/codium_cnl_w80_b8.svg \
  src/stable/src/vs/workbench/browser/media/code-icon.svg
do
  assert_not_contains '#237BFF' "${shared_svg}"
  assert_not_contains 'Generated by branding/generate-icons.mjs' "${shared_svg}"
done
grep -Fq 'Gradient_1' src/stable/src/vs/workbench/browser/media/code-icon.svg
assert_files_differ src/stable/resources/darwin/code.icns src/frederic/resources/darwin/code.icns
test -f patches/frederic/90-ui-frederic-home.patch
grep -Fq '#237BFF' patches/frederic/90-ui-frederic-home.patch
grep -Fq 'frederic-wordmark' patches/frederic/90-ui-frederic-home.patch
grep -Fq '.monaco-workbench.hc-black' patches/frederic/90-ui-frederic-home.patch
grep -Fq 'color: var(--vscode-foreground)' patches/frederic/90-ui-frederic-home.patch
grep -Fq 'default: ThemeSettingDefaults.COLOR_THEME_LIGHT' patches/frederic/90-ui-frederic-home.patch
grep -Fq 'default: false' patches/frederic/90-ui-frederic-home.patch

insider_url="$(sed -n "s|.*const insidersURL = '\(.*\)';|\1|p" patches/osx/00-ui-update-emulated-urls.patch | sed 's|!!GH_REPO_PATH!!|VSCodium/vscodium|g')"
[[ "${insider_url}" == 'https://github.com/VSCodium/vscodium-insiders/releases/latest' ]]

echo 'Frederic branding validation passed.'
