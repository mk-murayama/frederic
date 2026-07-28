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
test -f branding/source/frederic-icon-geometry.md
test -x branding/generate-icons.mjs
node --check branding/generate-icons.mjs
node branding/generate-icons.mjs --check
grep -Fq '#237BFF' branding/source/frederic-app-icon.svg
grep -Fq '#237BFF' branding/source/frederic-mark.svg
grep -Fq 'stroke-width="120.220"' branding/source/frederic-mark.svg
grep -Fq 'stroke-linecap="round"' branding/source/frederic-mark.svg
grep -Fq 'M512 100c218 0 291 0 352 60s60 134 60 352 0 291-60 352-134 60-352 60-291 0-352-60-60-134-60-352 0-291 60-352 134-60 352-60Z' branding/source/frederic-app-icon.svg
grep -Fq 'u = T / φ⁴ = 120.219980' branding/source/frederic-icon-geometry.md
grep -Fq 'δx = u/(2φ) = 37.150017' branding/source/frederic-icon-geometry.md
grep -Fq '474.849983' branding/source/frederic-icon-geometry.md
grep -Fq 'y₂ = y₁ + 2u = 780.820047' branding/source/frederic-icon-geometry.md
grep -Fq 'is `u = 120.220` vector units' branding/source/frederic-icon-geometry.md
assert_not_contains 'linearGradient' branding/source/frederic-app-icon.svg
assert_not_contains 'linearGradient' branding/source/frederic-mark.svg
assert_not_contains 'filter=' branding/source/frederic-app-icon.svg
assert_not_contains 'filter=' branding/source/frederic-mark.svg
assert_not_contains "icons', 'stable" branding/generate-icons.mjs
assert_not_contains "src', 'stable" branding/generate-icons.mjs
test -f src/frederic/resources/darwin/code.icns
test -f src/frederic/src/vs/workbench/browser/media/code-icon.svg
grep -Fq 'Generated by branding/generate-icons.mjs' src/frederic/src/vs/workbench/browser/media/code-icon.svg
grep -Fq '#237BFF' src/frederic/src/vs/workbench/browser/media/code-icon.svg
test -f branding/previews/frederic-icon-size-check.png

icon_check_directory="$(mktemp -d /tmp/frederic-icon-check.XXXXXX)"
trap 'rm -rf "${icon_check_directory}"' EXIT
iconutil -c iconset src/frederic/resources/darwin/code.icns -o "${icon_check_directory}/Frederic.iconset"
for icon_slot in \
  icon_16x16.png icon_16x16@2x.png \
  icon_32x32.png icon_32x32@2x.png \
  icon_128x128.png icon_128x128@2x.png \
  icon_256x256.png icon_256x256@2x.png \
  icon_512x512.png icon_512x512@2x.png
do
  [[ -s "${icon_check_directory}/Frederic.iconset/${icon_slot}" ]] || fail "ICNS slot ${icon_slot} is missing"
done

while IFS=: read -r icon_size icon_slot; do
  rsvg-convert -w "${icon_size}" -h "${icon_size}" branding/source/frederic-app-icon.svg -o "${icon_check_directory}/fresh-${icon_slot}"
done <<'ICON_SLOTS'
16:icon_16x16.png
32:icon_16x16@2x.png
32:icon_32x32.png
64:icon_32x32@2x.png
128:icon_128x128.png
256:icon_128x128@2x.png
256:icon_256x256.png
512:icon_256x256@2x.png
512:icon_512x512.png
1024:icon_512x512@2x.png
ICON_SLOTS

node - "${icon_check_directory}" branding/source/frederic-app-icon-preview.png <<'NODE'
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

function png(pathname) {
  const input = fs.readFileSync(pathname);
  if (input.readUInt32BE(0) !== 0x89504e47 || input.readUInt32BE(4) !== 0x0d0a1a0a) throw new Error(`${pathname} is not PNG`);
  let offset = 8;
  let width;
  let height;
  let colorType;
  const idat = [];
  while (offset < input.length) {
    const length = input.readUInt32BE(offset);
    const type = input.subarray(offset + 4, offset + 8).toString('ascii');
    const data = input.subarray(offset + 8, offset + 8 + length);
    if (type === 'IHDR') {
      width = data.readUInt32BE(0); height = data.readUInt32BE(4); colorType = data[9];
      if (data[8] !== 8 || ![2, 6].includes(colorType) || data[12] !== 0) throw new Error(`${pathname} must be non-interlaced 8-bit RGB/RGBA`);
    } else if (type === 'IDAT') idat.push(data);
    offset += length + 12;
  }
  const channels = colorType === 6 ? 4 : 3;
  const inflated = zlib.inflateSync(Buffer.concat(idat));
  const pixels = Buffer.alloc(width * height * 4);
  let previous = Buffer.alloc(width * channels);
  let cursor = 0;
  for (let y = 0; y < height; y += 1) {
    const filter = inflated[cursor++];
    const row = Buffer.from(inflated.subarray(cursor, cursor + width * channels));
    cursor += row.length;
    for (let i = 0; i < row.length; i += 1) {
      const left = i >= channels ? row[i - channels] : 0;
      const up = previous[i];
      const upLeft = i >= channels ? previous[i - channels] : 0;
      if (filter === 1) row[i] = (row[i] + left) & 255;
      else if (filter === 2) row[i] = (row[i] + up) & 255;
      else if (filter === 3) row[i] = (row[i] + Math.floor((left + up) / 2)) & 255;
      else if (filter === 4) {
        const p = left + up - upLeft;
        const pa = Math.abs(p - left), pb = Math.abs(p - up), pc = Math.abs(p - upLeft);
        row[i] = (row[i] + (pa <= pb && pa <= pc ? left : pb <= pc ? up : upLeft)) & 255;
      } else if (filter !== 0) throw new Error(`${pathname} uses unsupported PNG filter ${filter}`);
    }
    for (let x = 0; x < width; x += 1) {
      const source = x * channels;
      const target = (y * width + x) * 4;
      pixels[target] = row[source]; pixels[target + 1] = row[source + 1]; pixels[target + 2] = row[source + 2]; pixels[target + 3] = colorType === 6 ? row[source + 3] : 255;
    }
    previous = row;
  }
  return { width, height, pixels };
}

const dir = process.argv[2];
const previewPath = process.argv[3];
const slots = [[16, 'icon_16x16.png'], [32, 'icon_16x16@2x.png'], [32, 'icon_32x32.png'], [64, 'icon_32x32@2x.png'], [128, 'icon_128x128.png'], [256, 'icon_128x128@2x.png'], [256, 'icon_256x256.png'], [512, 'icon_256x256@2x.png'], [512, 'icon_512x512.png'], [1024, 'icon_512x512@2x.png']];
const rasters = new Map();
for (const [size, slot] of slots) {
  const fresh = png(path.join(dir, `fresh-${slot}`));
  const icns = png(path.join(dir, 'Frederic.iconset', slot));
  if (fresh.width !== size || fresh.height !== size || icns.width !== size || icns.height !== size || !fresh.pixels.equals(icns.pixels)) {
    throw new Error(`ICNS slot ${slot} differs from fresh ${size}px rsvg-convert output`);
  }
  rasters.set(size, fresh);
}
const preview = png(previewPath);
const fresh1024 = rasters.get(1024);
if (preview.width !== 1024 || preview.height !== 1024 || !preview.pixels.equals(fresh1024.pixels)) {
  throw new Error('Frederic 1024px preview differs from fresh canonical rsvg-convert output');
}

const phi = (1 + Math.sqrt(5)) / 2;
const u = 824 / phi ** 4;
const stemX = 512 - u / phi + u / (2 * phi);
const y1 = 512 + u / phi ** 3;
const apertureX = stemX + u / phi;
const stemProbeY = y1 + u;
const markBounds = { left: stemX - u - u / 2, right: stemX + phi * u + u / 2, top: y1 - phi ** 2 * u - u / 2, bottom: y1 + 2 * u + u / 2 };
function blue(raster, x, y) {
  const index = (y * raster.width + x) * 4;
  const [r, g, , alpha] = raster.pixels.subarray(index, index + 4);
  if (alpha < 128) return 0;
  return Math.max(0, Math.min(1, (255 - r) / 220, (255 - g) / 132)) * alpha / 255;
}
function connected(raster) {
  const bluePixels = [];
  for (let y = 0; y < raster.height; y += 1) for (let x = 0; x < raster.width; x += 1) if (blue(raster, x, y) >= 0.25) bluePixels.push([x, y]);
  const keys = new Set(bluePixels.map(([x, y]) => `${x},${y}`));
  const queue = [bluePixels[0]];
  const seen = new Set([queue[0].join(',')]);
  for (let head = 0; head < queue.length; head += 1) {
    const [x, y] = queue[head];
    for (let dy = -1; dy <= 1; dy += 1) for (let dx = -1; dx <= 1; dx += 1) {
      const key = `${x + dx},${y + dy}`;
      if (keys.has(key) && !seen.has(key)) { seen.add(key); queue.push([x + dx, y + dy]); }
    }
  }
  return seen.size === bluePixels.length;
}
function apertureRun(raster) {
  const x = Math.round(apertureX * raster.width / 1024);
  const runs = [];
  let start = -1;
  for (let y = 0; y < raster.height; y += 1) {
    if (blue(raster, x, y) < 0.25) { if (start < 0) start = y; }
    else if (start >= 0) { runs.push([start, y - 1]); start = -1; }
  }
  if (start >= 0) runs.push([start, raster.height - 1]);
  return Math.max(0, ...runs.filter(([from, to]) => from > 0 && to < raster.height - 1 && blue(raster, x, from - 1) >= 0.25 && blue(raster, x, to + 1) >= 0.25).map(([from, to]) => to - from + 1));
}
for (const [size, minimumAperture] of [[16, 1], [32, 2]]) {
  const raster = rasters.get(size);
  if (!connected(raster)) throw new Error(`${size}px blue mark must be one 8-connected component`);
  const gap = apertureRun(raster);
  if (gap < minimumAperture) throw new Error(`${size}px hook/crossbar aperture is ${gap}px; expected ${minimumAperture}px`);
  if (size === 16) {
    const y = Math.round(stemProbeY * size / 1024);
    const coverage = [...Array(size).keys()].reduce((sum, x) => sum + blue(raster, x, y), 0);
    if (coverage < 1.5) throw new Error(`16px lower-stem coverage is ${coverage.toFixed(3)}px; expected 1.5px`);
    console.log(`16px raster checks passed: lower stem ${coverage.toFixed(3)}px, aperture ${gap}px at alpha >= 128.`);
  }
}
const raster32 = rasters.get(32);
for (let y = Math.ceil(markBounds.top * 32 / 1024); y <= Math.floor(markBounds.bottom * 32 / 1024); y += 1) for (let x = Math.ceil(markBounds.left * 32 / 1024); x <= Math.floor(markBounds.right * 32 / 1024); x += 1) {
  if (blue(raster32, x, y) < 0.25 && blue(raster32, x - 1, y) >= 0.25 && blue(raster32, x + 1, y) >= 0.25 && blue(raster32, x, y - 1) >= 0.25 && blue(raster32, x, y + 1) >= 0.25) {
    throw new Error(`32px mark has a four-side-enclosed white pinhole at ${x},${y}`);
  }
}
console.log('ICNS slots match fresh rsvg-convert rasters through 1024px; 32px aperture and pinhole checks passed.');
NODE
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
