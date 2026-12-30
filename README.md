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

Packages are available for amd64 and arm64, signed with [this key](https://github.com/alshdavid/mirrors/releases/download/apt/alshdavid.asc).

On Debian and Ubuntu, add the apt repository:

```bash
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://github.com/alshdavid/mirrors/releases/download/apt/alshdavid.asc | sudo tee /etc/apt/keyrings/alshdavid.asc >/dev/null
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/alshdavid.asc] mirror+https://github.com/alshdavid/mirrors/releases/download/apt/mirrors.txt apt/" \
  | sudo tee /etc/apt/sources.list.d/alshdavid.list
sudo apt update && sudo apt install just
```

On Fedora and Amazon Linux 2023, add the dnf repository:

```bash
sudo curl -fsSL -o /etc/yum.repos.d/alshdavid.repo https://github.com/alshdavid/mirrors/releases/download/dnf/alshdavid.repo
sudo dnf install gh
```

Packages use the upstream name, so they can replace your distro's package of the same name, including during `apt upgrade` or `dnf upgrade`. For example, `nodejs` can move up several major versions.

- **Node.js:** Install `nodejs-lts` for the LTS version or `nodejs-next` for the newest. `nodejs-lts` is another name for this repo's `nodejs` package, and always gets this repo's version rather than your distro's. Only one can be installed at a time. Global npm tools stay when you switch, but ones with compiled parts may need `sudo npm rebuild -g`. With dnf, switch using `sudo dnf swap nodejs nodejs-next`. To replace the distro's version on Fedora, use `sudo dnf install --allowerasing nodejs-lts`. On Amazon Linux, run `sudo dnf remove 'nodejs*'` first.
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
