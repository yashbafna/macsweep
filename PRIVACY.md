# MacSweep privacy notes

MacSweep is a local macOS storage review app by Yash Bafna.

- A scan starts only when you click **Scan storage**. Search starts only when you click **Search**. Both read file names, paths, sizes, and basic file properties in accessible folders under your home directory. They do not read file contents.
- Storage insights are calculated on your Mac from the latest scan. MacSweep does not save scan results, collect usage telemetry, require an account, or send file information to a server.
- Scanning and searching do not move files. MacSweep moves only eligible files you select to Trash after confirmation. **Select all** can include eligible files beyond the 100 displayed in a category. MacSweep does not empty Trash.
- macOS may deny access to some folders. MacSweep skips known protected locations, reports other denied paths in Scan coverage, and does not bypass macOS permissions. Users may optionally grant broader access in System Settings; MacSweep cannot grant access to itself.
- The contact link to [yashbafna.com](https://yashbafna.com) opens your default browser only when you choose it.
- Screenshots or screen recordings you choose to share can reveal file names and paths shown in MacSweep. Review them before posting.

These notes describe version 0.1.0. Review them if the app changes.
