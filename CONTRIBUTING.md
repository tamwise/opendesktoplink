# Contributing

Thanks for your interest in OpenDesktopLink. It's a small tool, so the process
is light.

## Bugs and ideas

Open an issue describing what you saw versus what you expected. For bugs, please
include your distribution and desktop environment, the `.desktop` file you were
opening (with any private URL redacted), and the exit code you got.

## Building

```sh
sudo apt install fpc dpkg-dev desktop-file-utils lintian
./build-deb.sh
```

The build runs `desktop-file-validate` and `lintian` automatically when they are
present; please make sure both are clean before opening a pull request.

## Pull requests

Keep changes focused and explain the reasoning in the PR description. The code
favours a small dependency footprint (RTL-only Free Pascal) and explicit,
documented exit codes — please keep that style.

## Licensing of contributions

This project is licensed under the GNU General Public License, version 3 or
later (GPL-3.0-or-later). By submitting a contribution you agree that it is
provided under those same terms.
