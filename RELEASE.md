# MacSweep release checklist

The local release app is small (about 3.7 MB) and runs on Apple Silicon Macs with macOS 13 or newer. The source folder's Swift build caches are not part of the app.

## Completed locally

- Release build, scanner/search/cleanup-eligibility smoke test, and visual checks of About, Privacy, Terms, Search, and empty states.
- Local privacy notes, Terms draft, and security notes.
- Ad hoc signature for this Mac. No Apple Developer ID certificate is installed here.

## Recommended before a frictionless public binary release

1. Obtain an Apple Developer Program membership and a Developer ID Application certificate.
2. Sign the release app with hardened runtime using `MACSWEEP_SIGNING_IDENTITY` and the package script.
3. Notarize the signed app with Apple's notary service and staple the ticket. Test the downloaded archive on a clean Mac with Gatekeeper enabled.
4. Test permission prompts, scanning, searching, large selections, stopping cleanup, and Trash recovery on a separate Mac or test account. Do not use valuable files for cleanup tests.
5. Have the Terms and privacy claims reviewed before public release. Publish a stable privacy-policy URL and support contact.
6. Review screenshots and source for private paths, credentials, and generated build caches before uploading. Publish binaries as GitHub Release assets, not as Git-tracked source files.

The current package targets Apple Silicon. Build and test an Intel or universal app if you want to support Intel Macs.

## Mac App Store

The Mac App Store is a separate release path. Apple requires App Sandbox, an Xcode submission build, App Review, and a privacy-policy URL. MacSweep's current home-wide scanner is not sandbox-ready; redesign file access around user-chosen folders and security-scoped bookmarks before submitting.

The 0.1.0 DMG is ad hoc signed and not notarized. It can be shared for testing with clear Gatekeeper instructions, but recipients may need to use Open Anyway. Do not describe it as a seamless installer.
