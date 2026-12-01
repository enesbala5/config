# Plan: Establish the AWS baseline.

- Status: draft
- Created: 2026-11-30T21:38:44.081Z
- Project: `/home/e/config`

## Steps

- [ ] 1. Establish the AWS baseline.
- [ ] 2. Identify the desktop runtime without launching ...
- [ ] 3. Look for working community builds.
- [ ] 4. Browser fallback.
- [ ] 5. Report the practical recommendation.

## Plan

Plan:
1. **Establish the AWS baseline.** Both [the download page](https://aws.amazon.com/quick/download/) and [the desktop guide](https://docs.aws.amazon.com/quick/latest/userguide/getting-started-desktop.html) list only Apple Silicon macOS and x64 Windows desktop builds. The guide documents connecting local folders. Check dated release notes or archived pages when available; the current snapshot alone cannot establish changes since 2026-11-30.
2. **Identify the desktop runtime without launching an installer.** Look for public build metadata or inspect installer contents read-only. If Electron is confirmed, check for platform-specific modules and helpers before judging Linux Electron repackaging or Windows-on-Wine. Electron alone does not make either build portable.
3. **Look for working community builds.** Search GitHub, nixpkgs issues and PRs, NixOS Discourse, r/nixos, and package catalogs for Wine reports, AppImages, Flatpaks, and Nix derivations. Count a result as viable only if there’s evidence that sign-in and local-folder access work, not just that the app launches.
4. **Verify the browser fallback.** AWS links official Chrome, Edge, and Firefox extensions. Check their compatibility with Nix-managed browsers and distinguish manual file uploads from persistent folder access. A browser extension is not evidence of a desktop-equivalent folder connector.
5. **Report the practical recommendation.** Separate AWS-supported options, verified community workarounds, and untested ideas. If no desktop route is verified, recommend the web app and state exactly which local-file features are available.

**Files to modify:** None. No installers or extensions will be installed. Waiting for approval to continue.
