# Frederic branding implementation plan

## Checkpoint

C1: implementation-start review

## Goal

Turn the stable macOS VSCodium build into a distinct product named `Frederic`
while preserving the upstream VSCodium patch/build workflow.

## User-visible acceptance criteria

- Launchpad and the `.app` bundle show `Frederic`.
- The macOS application menu, About item/dialog, and Dock label show `Frederic`.
- The command-line application name and URL protocol use `frederic`.
- The macOS bundle identifier is `io.github.mk-murayama.frederic`.
- The stable macOS app uses a Frederic icon derived from the approved visual
  direction: white field, solid blue (`#237BFF`), restrained Apple-style form.
- Startup opens a Frederic-branded home based on the existing Getting Started
  editor. It keeps working Open/New/Recent actions and respects a user's
  `workbench.startupEditor` preference.
- Existing VSCodium user data and updater identity are not reused.

## Observed implementation boundaries

- `prepare_vscode.sh` sets VSCodium product fields and then merges the repository
  root `product.json` last, so the root overlay is the central product metadata
  override.
- macOS menu and About labels read `nameShort` / `nameLong`.
- Electron packaging reads `nameLong`, `nameShort`,
  `darwinBundleIdentifier`, and `resources/darwin/code.icns`.
- Common patches apply before `patches/user/*.patch`; a Frederic home patch in
  `patches/frederic/` can build on VSCodium's existing Welcome modifications
  and is applied only to stable macOS Frederic builds.
- The existing update endpoints point at VSCodium releases. Frederic does not
  yet have a compatible versions feed.

## Proposed implementation

1. Add stable product identity overrides:
   - `nameShort` / `nameLong`: `Frederic`
   - `applicationName`: `frederic`
   - `dataFolderName`: `.frederic`
   - `sharedDataFolderName`: `.frederic-shared`
   - `urlProtocol`: `frederic`
   - `serverApplicationName`: `frederic-server`
   - `serverDataFolderName`: `.frederic-server`
   - `tunnelApplicationName`: `frederic-tunnel`
   - `darwinBundleIdentifier`: `io.github.mk-murayama.frederic`
   - issue/repository URLs: `mk-murayama/frederic`
2. Set local and stable macOS workflow brand variables to Frederic. Disable
   product self-update and compile the CLI without
   `VSCODE_CLI_UPDATE_ENDPOINT` / `VSCODE_CLI_DOWNLOAD_ENDPOINT` until a
   Frederic-compatible release feed exists, so a Frederic build can never
   install VSCodium binaries over itself. Apply the existing update-disable
   patch directly without renaming it in the repository worktree.
3. Create original, reproducible app-icon and mark SVG sources and generate a
   dedicated `src/frederic/` overlay with `node branding/generate-icons.mjs`.
   Copy its macOS `code.icns` and in-app `code-icon.svg` only into stable macOS
   Frederic builds; shared VSCodium stable assets remain unchanged.
   Existing document/file-type `.icns` files are explicitly out of scope and
   retain their current associations. Keep the earlier splash PNGs as concept
   evidence, not as the icon source.
4. Add `patches/frederic/90-ui-frederic-home.patch` that makes the existing Welcome
   header a centered Frederic wordmark in solid `#237BFF`, removes the generic
   subtitle, and retains existing functional lists. Default a new Frederic
   profile to the light theme so its first home is white; explicit user theme
   choices remain supported. Use local CSS only, no
   remote image or startup network dependency. Support light/dark/high-contrast
   themes and reduced motion; do not add decorative animation. Disable
   `workbench.welcomePage.extraAnnouncements` by default and hide the empty
   announcements block so the Frederic home neither fetches nor displays
   VSCodium announcements. Do not touch the built-in announcements replacement
   marker.
5. Add narrow repository-level validation covering product identity, updater
   isolation, SVG/ICNS presence, and patch application. Generated-product
   identity checks are explicitly limited to macOS-relevant fields
   (`nameShort`, `nameLong`, `applicationName`, `dataFolderName`,
   `sharedDataFolderName`, `urlProtocol`, server/tunnel names,
   `darwinBundleIdentifier`, issue URLs, and the absence of update endpoints).
   Unrelated Win32/Linux fields are not used as evidence for macOS completion.

## Scope and exclusions

- Initial completed artifact: stable macOS arm64 on this Apple Silicon host.
- No signing, notarization, release publication, or GitHub Actions secret
  changes.
- No user-data migration from VSCodium.
- No new external dependency.
- Microsoft/VSCodium license and attribution remain intact.
- Linux, Windows, and Insiders packaging retain the upstream VSCodium identity
  and shared visual assets in this pass.
- `io.github.mk-murayama.frederic` is the final bundle ID for this fork. It is
  tied to the authenticated GitHub namespace rather than an unverified domain.
  Changing it later would reset macOS TCC, Keychain, and preference identity,
  so this delivery intentionally accepts it as stable.

## Tier 2 ownership ledger

- Product identity and build configuration:
  `product.json`, `product.frederic.json`, `README.md`, `utils.sh`,
  `dev/build.sh`, `prepare_vscode.sh`,
  `build_cli.sh`, stable macOS workflows, and focused validation scripts/tests.
- Icon:
  Frederic source SVGs and stable macOS/in-app icon outputs only.
- Home:
  `patches/frederic/90-ui-frederic-home.patch` only; the disposable `vscode/`
  checkout is used to author/verify the patch and is not committed.

No task may change credentials, safety controls, external releases, or paths
outside this repository.

## Verification gates

1. Shell/JSON syntax and focused brand validation.
2. Apply the complete VSCodium patch stack to pinned VS Code 1.126.0.
3. Run `npm run eslint --
   src/vs/workbench/contrib/welcomeGettingStarted/browser/gettingStarted.ts`
   and `npm run stylelint --
   src/vs/workbench/contrib/welcomeGettingStarted/browser/media/gettingStarted.css`
   in the fully patched `vscode/` checkout, followed by `npm run compile-client`
   if dependencies are available.
4. Build the stable macOS arm64 application if local prerequisites permit.
5. Inspect `Frederic.app/Contents/Info.plist`, icon resources, app binary paths,
   generated `product.json`, and CLI names.
6. Launch with a fresh temporary user-data directory and inspect the home,
   menu, About, and Dock if the build succeeds.

## Decisions for confirmation in C1

- Is compiling both Electron and CLI update paths without VSCodium endpoints
  sufficient updater isolation?
- Does modifying the existing Getting Started header satisfy “dedicated home”
  without creating an upstream-fragile custom EditorPane?
- Are stable macOS completion and explicit cross-platform exclusions the right
  first delivery boundary?
