# OpenDesktopLink

A small command-line utility that reads a freedesktop.org `.desktop` *link*
file, extracts its `URL`, and opens that URL in the default web browser via
`xdg-open`.

It handles **link** entries only (`Type=Link`, the `URL=` key). Application
entries (`Type=Application`, which use `Exec=`) are deliberately **not**
executed — the tool opens links, it does not launch programs.

## Why

OpenDesktopLink was written for Linux Mint (Cinnamon/Nemo), where opening a
`.desktop` *link* to a website is sometimes unreliable — clicking one can
stall, fail, or be noticeably slow. This is a small, fast handler you can
install in place of the default so those links open snappily and consistently.
It's aimed at people who like dropping website links onto their desktop and
want them to "just work."

Because it's a plain command with distinct exit codes, it's equally useful away
from the desktop: scripts, automation, CLI, and headless or minimal
environments where nothing handles link entries natively.

## Requirements

- A Unix-like system with `xdg-open` (the `xdg-utils` package) for runtime.
- Free Pascal Compiler (`fpc`) and `dpkg-deb` to build the `.deb`.

## Building

From the project directory:

```sh
./build-deb.sh            # builds version 1.0.0
./build-deb.sh 1.1.0      # or pass a version explicitly
```

The result lands in `dist/opendesktoplink_<version>_<arch>.deb`.
`lintian` runs automatically if it is installed.

## Installing

```sh
sudo apt install ./dist/opendesktoplink_1.0.0-1_amd64.deb
```

This installs:

| Path | Purpose |
| --- | --- |
| `/usr/bin/opendesktoplink` | the binary |
| `/usr/share/man/man1/opendesktoplink.1.gz` | the man page |
| `/usr/share/applications/opendesktoplink.desktop` | MIME handler registration |
| `/usr/share/doc/opendesktoplink/` | README, LICENSE, copyright, changelog |

## Usage

```sh
opendesktoplink path/to/file.desktop
opendesktoplink --help
```

A minimal link file looks like:

```ini
[Desktop Entry]
Type=Link
Name=GNU
URL=https://www.gnu.org
```

### Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Success (URL handed to `xdg-open`, or help requested) |
| 1 | The `.desktop` file does not exist |
| 2 | No `URL` key found in the `[Desktop Entry]` group |
| 3 | `xdg-open` failed (its output is printed to stderr) |
| 4 | An unexpected error occurred |
| 64 | Usage error — no/invalid arguments (`EX_USAGE` from `sysexits.h`) |

Informational lines go to stdout; all errors go to stderr, so the two streams
can be redirected independently.

## File-manager association (optional)

The package registers `opendesktoplink` as a handler for the
`application/x-desktop` MIME type, so it appears under **Open With**. To make
it your default for that type:

```sh
xdg-mime default opendesktoplink.desktop application/x-desktop
```

A note on how this behaves in practice, on Nemo (Cinnamon) in particular:

- A `.desktop` file that is **not** marked executable is treated as ordinary
  data of type `application/x-desktop`, so your *Open With* default — including
  `opendesktoplink` — is used.
- A `.desktop` file that **is** marked executable (a "trusted" / "Allow
  Launching" launcher) is handled natively by the file manager, which bypasses
  the MIME association entirely and opens the URL itself.

So the association reliably applies to non-executable link files. If a file
gets the executable bit set, the file manager takes over for that file.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE) for the full text. After install, the
licence is also available at `/usr/share/doc/opendesktoplink/LICENSE`.

## Author

Mark Wood, 2026. https://www.geekspace.org
