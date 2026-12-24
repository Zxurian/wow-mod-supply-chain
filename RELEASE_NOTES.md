## [0.12.5] - 2026-12-24
### Vendors
- ForeverDB is now optional: Supply Chain no longer installs it, because it uses a lot of memory (about 100 MB once loaded). If you have it installed, Supply Chain still knows vendors you have never visited, from ForeverDB. Without it, Supply Chain knows only the vendors you have visited, and no longer mentions ForeverDB in chat.
- If another addon has already loaded ForeverDB, Supply Chain uses it as it is.
