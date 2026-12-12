# MacSweep security notes

MacSweep is an early local storage utility by Yash Bafna. It has not received an independent security audit.

- Scanning, searching, and storage insights use local file metadata. The current source has no telemetry or file-upload code. Opening the contact link uses the user's browser.
- MacSweep skips symbolic links while scanning and known protected locations. It marks Git internals, application packages, app data, cloud files, Trash, and other home files as view-only. It does not scan protected macOS system directories.
- Before cleanup, MacSweep checks that each selected item remains an eligible regular file under the user's home folder and has the same size as when scanned. It moves eligible items to Trash after confirmation; it never empties Trash. Cleanup can be stopped between files.
- Filesystem contents can change between checking and moving a file. No desktop utility can eliminate that race completely without stronger OS-level coordination. Users should keep backups and review selections, especially bulk selections.
- The current local build is ad hoc signed and not notarized. Public binary distribution requires a Developer ID signature, hardened runtime, notarization, and testing on a clean Mac.

Report suspected vulnerabilities through [yashbafna.com](https://yashbafna.com). Do not publish private file paths, credentials, or user data in a public issue.
