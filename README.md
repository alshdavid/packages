# Package Mirrors

### [https://alshdavid.github.io/mirrors](https://alshdavid.github.io/mirrors)

This repo contains mirrors for commonly used applications. Applications are repackaged into multiple archive formats with names and package directory structures normalized.

Applications are published as Github releases on this repo, with a normalized naming convention;

```
{package-name}-{semver}
{package-name}-latest
```

A Github action runs routinely to scan projects for updates, automatically publishing a [Github release](https://github.com/alshdavid/mirrors/releases) when updates are detected.


## Instructions

### Install a Binary

```bash
# Download the latest GH Cli to the current directory
curl -L https://github.com/alshdavid/mirrors/releases/download/gh-latest/gh-linux-amd64.tar.gz | tar -xzf - -C .
./gh --version

curl -L https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-amd64.tar.gz | tar -xzf - -C .
./bin/node --version
```

### Linux Packages

The newest release of each package also has `.deb` and `.rpm` files for amd64 and arm64. The `.rpm` files are signed with [this key](https://alshdavid.github.io/mirrors/alshdavid.asc).

```bash
# Debian, Ubuntu
curl -LO https://github.com/alshdavid/mirrors/releases/download/just-1.60.0/just_1.60.0-1_amd64.deb
sudo apt install ./just_1.60.0-1_amd64.deb

# Fedora, Amazon Linux
sudo rpm --import https://alshdavid.github.io/mirrors/alshdavid.asc
sudo dnf install https://github.com/alshdavid/mirrors/releases/download/just-1.60.0/just-1.60.0-1.x86_64.rpm
```

Packages use the upstream name, so they can replace your distro's package of the same name.

- **Node.js:** `nodejs` is the LTS version and `nodejs-next` is the newest. Only one can be installed at a time. On Fedora, use `--allowerasing` to replace the distro's version. On Amazon Linux, remove the distro's version first, and use the name `nodejs-lts` because `nodejs` gets Amazon's version.
- **Python:** `python3.11-standalone` to `python3.15-standalone` can be installed side by side and leave the system Python alone. Each adds one command, such as `python3.13`, in `/usr/local/bin`, which normally runs instead of the distro's `python3.13`. Use a virtual environment for your projects: `python3.13 -m venv .venv`.

### Supported Platforms

Binary support depends on the project but most projects have.

- Linux AMD64
- Linux ARM64
- MacOS ARM64
- Windows AMD64

Some, but not all projects have.

- Windows ARM64

Where possible, projects are recompiled to add support for these targets.

```
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-amd64.tar.gz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-arm64.tar.gz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-macos-arm64.tar.gz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-windows-amd64.tar.gz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-windows-arm64.tar.gz
```

### Archive Formats

To maximize compatibility, applications are repackaged and the contents flattened (if required) as:

- `.zip`
  - Maximum compatibility
  - Worst compression
  - Worst tooling
- `.tar.gz`
  - Supported on Windows 10+, MacOS, Linux
  - Moderate compression
  - Supports streamed decompression (one line download/extract)
- `.tar.xz`
  - Supported on Linux and MacOS
  - Best compressions
  - Supports streamed decompression (one line download/extract)

```
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-amd64.tar.gz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-amd64.tar.xz
https://github.com/alshdavid/mirrors/releases/download/nodejs-latest/nodejs-linux-amd64.zip
```
