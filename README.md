# MacSweep

A native SwiftUI app for reviewing storage on your Mac. MacSweep scans accessible file metadata in your home folder, highlights large files and common developer caches, and moves only files you select to macOS Trash after confirmation.

**Version:** 0.1.0 · **Platform:** Apple Silicon, macOS 13 or later · **License:** MIT

Created by **Yash Bafna** with AI-assisted implementation using **OpenAI Codex**. Yash directed the product, reviewed changes, and is responsible for maintaining this repository. AI assistance does not imply an independent security audit. See [Security](SECURITY.md) for known limits.

## What it does

- Scans names, paths, sizes, and basic properties of accessible regular files under the current user's home folder. It does not read file contents.
- Groups files into categories such as Documents, Downloads, media, caches, developer files, and AI model directories. Storage insights are calculated on device.
- Shows large locations and up to 100 large files per category. Sort file rows by clicking **Size**, search by name and minimum size, or reveal a file with **Show** in Finder.
- Lets you select individual eligible files, the **10 largest eligible** files in a category or inspected location, or **all eligible** files. The 10 largest are chosen from the full eligible scan set, even when some are outside the 100 displayed rows.
- Moves selected eligible files to Trash only after confirmation. It never empties Trash. Bulk selection may include files not individually displayed.
- Marks app data, cloud files, Trash, protected locations, Git internals, and other managed paths as view only. It skips symbolic links and protected macOS system folders.

MacSweep's sizes are estimates of files it found, **not guaranteed reclaimable space**. APFS clones, snapshots, files in Trash, and macOS Storage categories can cause different numbers. The app cannot measure exact System Data usage or bypass macOS folder permissions.

## Install

A disk image is provided in [GitHub Releases](https://github.com/yashbafna/macsweep/releases) when a release is published. Open the DMG, drag **MacSweep** into **Applications**, then launch it.

The current 0.1.0 build is ad hoc signed and **not notarized**. macOS may block the first launch on another Mac. If you trust the download, open it from Applications and use **System Settings → Privacy & Security → Open Anyway**. You do not need Developer Mode. See [Release process](RELEASE.md) for the requirements of a normal public download without this extra step.

macOS may ask for Documents, Desktop, and Downloads access separately. MacSweep cannot grant itself access to every folder. It reports inaccessible paths in **Scan coverage**; optional Full Disk Access must be granted manually in System Settings.

## Build from source

Use Apple Silicon macOS 13+ with Swift 6 / Xcode Command Line Tools or Xcode. From the repository root:

```sh
swift run MacSweep
```

For a release build:

```sh
swift build -c release
```

For the scanner smoke test:

```sh
swiftc Sources/MacSweep/Scanner.swift Tests/ScannerSmoke/main.swift -o /tmp/macsweep-scanner-smoke
/tmp/macsweep-scanner-smoke
```

The project also includes `scripts/package-release.sh` to create a local `.app` bundle. Its default signature is ad hoc, so do not present that output as notarized.

## Privacy and safety

Scan results stay on the user's Mac. The app does not require an account, collect usage telemetry, or send file information to a server. The contact link opens the user's browser only when clicked. Scanning and searching are read only; cleanup is user initiated and confirmed.

Review [Privacy](PRIVACY.md), [Terms](TERMS.md), and [Security](SECURITY.md) before using or distributing the app. Back up important files before cleanup. Terms have not been professionally reviewed.

## Contribute

Issues and pull requests are welcome. Please read [Contributing](CONTRIBUTING.md) first. Do not post private file paths, scan screenshots containing personal data, credentials, or crash logs with sensitive information. For suspected security issues, use the contact route in [Security](SECURITY.md) rather than a public issue.

This repository contains source code and app artwork. Build caches, local app bundles, and DMG/ZIP release archives are excluded from Git; binary releases belong in GitHub Releases.
