# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.5] - 2026-12-22

### Fixed
- A login already saved for a letter that is not mapped was replaced, and deleted when the new connection failed. It is left
  alone now, and map-drive says so. The same for a leftover automount unit.
- `--remove` with a server that no longer answers: the drive could count as disconnected while it was still mounted, and its
  settings were removed. The list of mounts decides now, which also answers when the server is gone.

## [0.1.4] - 2026-12-22

### Fixed
- `--remove` no longer says "removed" when sudo was refused or the drive is still in use.
- When reconnect-at-boot cannot be switched on, it says so instead of promising it, and keeps the drive connected.
- Ctrl+C during setup really stops it, and takes back everything made so far, the saved login included.
- The KDE sidebar file is written beside the original and renamed, so a crash cannot damage it.

### Docs
- Plain-English code comments, section by section (no code changes).

## [0.1.3] - 2026-12-09

### Security
- A mapped drive's files and folders were mounted 0644/0755, so every local account on the PC could read the share
  with the owner's NAS login. New mappings are owner-only (0600/0700). Existing drives: remove and map again, or
  change `file_mode`/`dir_mode` in `/etc/systemd/system/mnt-<letter>.mount`.
- A `%` in a share name was expanded by systemd in the generated unit; it is now escaped.
- The temporary copy of the NAS password is removed even when mapping is interrupted.
- Regression test for the 0.1.2 control-character check. (Claude weekly audit 2026-12-09.)

## [0.1.2] - 2026-12-08

### Security
- A share name containing a newline (or another control character) could add extra lines to the systemd mount
  unit / fstab entry written as root. Such names are now refused.

## [0.1.1] - 2026-11-24

### Fixed
- The computer (sudo) password is now asked first, with a clear label, before the server
  username and password. Before, the sudo prompt came right after the server password and was easy
  to answer with the server password, which locked the account after three tries.
- Explains the temporary account lock when the computer password is refused.
- Server usernames and passwords that start or end with spaces are kept as typed.

## [0.1.0] - 2026-11-24

### Added
- First public release: map an SMB/CIFS share by UNC path to a drive letter at `/mnt/<letter>`,
  reconnecting with a systemd automount, credentials in a root-only file.
- Sidebar entries for KDE (Dolphin and file dialogs) and GTK file managers.
- `--list`, `--remove`, `--version`; optional `/etc/map-drive.conf` with `DEFAULT_LETTER`,
  `DEFAULT_SHARE` and `MOUNT_OPTIONS`.
- Automatic rollback when the first connection fails.

[Unreleased]: https://github.com/H0m3Lab/map-drive/compare/v0.1.5...HEAD
[0.1.5]: https://github.com/H0m3Lab/map-drive/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/H0m3Lab/map-drive/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/H0m3Lab/map-drive/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/H0m3Lab/map-drive/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/H0m3Lab/map-drive/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/H0m3Lab/map-drive/releases/tag/v0.1.0
