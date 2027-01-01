# Package Mirrors

This repo contains mirrors for commonly used applications.

## Package List

Names are for `apt`, `dnf`, `brew` and `scoop`.

| Package | Description | Linux | MacOS | Windows |
| --- | --- | :---: | :---: | :---: |
| `bifrost` | AI gateway, with a [service](#bifrost-service) | ✅ | | |
| `cargo-xfmt` | Format Rust code with unstable options on stable Rust | ✅ | ✅ | ✅ |
| `claude-code` | Claude Code, run as `claude`, in a [wrapper](https://github.com/alshlabs/binutils/tree/main/cmd/claude) that sets defaults ([proprietary](https://github.com/anthropics/claude-code/blob/main/LICENSE.md)) | ✅ | ✅ | ✅ |
| `deno` | JavaScript and TypeScript runtime | ✅ | ✅ | ✅ |
| `eza` | Modern alternative to `ls` | ✅ | ✅ | ✅ |
| `flatdir` | Flatten a directory tree | ✅ | ✅ | ✅ |
| `fnm` | Node.js version manager | ✅ | ✅ | |
| `gh` | GitHub CLI | ✅ | ✅ | ✅ |
| `git-ai` | Write commit messages and pull requests with AI | ✅ | ✅ | ✅ |
| `go` | Go toolchain | ✅ | ✅ | ✅ |
| `http-server-rs` | Static HTTP server | ✅ | ✅ | ✅ |
| `hyperfine` | Benchmarking tool | ✅ | ✅ | ✅ |
| `just` | Command runner | ✅ | ✅ | ✅ |
| `lightpanda` | Headless browser for AI and automation | ✅ | ✅ | |
| `nodejs-lts` | Node.js, LTS version | ✅ | ✅ | ✅ |
| `nodejs-next` | Node.js, newest version (replaces `nodejs-lts`) | ✅ | ✅ | ✅ |
| `oha` | HTTP load generator | ✅ | ✅ | ✅ |
| `opencode` | AI coding agent for the terminal | ✅ | ✅ | ✅ |
| `pi` | AI coding agent for the terminal, in a [wrapper](https://github.com/alshlabs/binutils/tree/main/cmd/pi) that adds ACP and MCP modes | ✅ | ✅ | ✅ |
| `procplot` | Record a command's resource usage as CSV | ✅ | ✅ | ✅ |
| `python3.X-standalone` | Python 3.11 to 3.15, run as `python3.X` | ✅ | ✅ | ✅ |
| `rrm` | Find and remove files recursively | ✅ | ✅ | ✅ |
| `sail-proxy-rs` | OpenAI-compatible proxy for Sail Research, with a [service](#sail-proxy-service) on Linux | ✅ | ✅ | ✅ |
| `spark` | Web GUI for LLMs, backed by Bifrost, with a [service](#spark-service) on Linux ([noncommercial](https://github.com/alshlabs/spark/blob/main/LICENSE.md)) | ✅ | ✅ | ✅ |
| `terraform` | Infrastructure as code tool | ✅ | ✅ | ✅ |
| `vacpack` | Compression utility (was `8zip`) | ✅ | ✅ | ✅ |
| `vultr-cli` | Vultr command line tool | ✅ | ✅ | ✅ |
| `zenith` | System monitor | ✅ | ✅ | |

## Package Managers

The Linux repositories support amd64 and arm64, and are signed with [this key](https://alshdavid.github.io/packages/alshdavid.asc). These can replace your distro's package of the same name.

### Debian / Ubuntu

```bash
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://alshdavid.github.io/packages/alshdavid.asc | sudo tee /etc/apt/keyrings/alshdavid.asc >/dev/null
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/alshdavid.asc] mirror+https://alshdavid.github.io/packages/apt/mirrors.txt apt/" \
  | sudo tee /etc/apt/sources.list.d/alshdavid.list
sudo apt update
```

```
# To install
sudo apt install gh
```

### Fedora / Amazon Linux 2023

```bash
sudo curl -fsSL -o /etc/yum.repos.d/alshdavid.repo https://alshdavid.github.io/packages/alshdavid.repo
```

```
# To install
sudo dnf install gh
```


### macOS (Apple Silicon)

```bash
brew tap alshdavid/packages https://github.com/alshdavid/packages
brew trust alshdavid/packages

# To install
brew install alshdavid/packages/gh
```

Use the full name, as `brew install gh` installs Homebrew's own version. Python isn't added to `PATH`; run it with `$(brew --prefix)/opt/python3.13-standalone/bin/python3.13`.

### Windows

Needs [Scoop](https://scoop.sh) and Git (`scoop install git`).

```powershell
scoop bucket add alshdavid https://github.com/alshdavid/packages

# To install
scoop install alshdavid/gh
```

Use the full name, as `scoop install gh` installs Scoop's own version. If a tool reports that `VCRUNTIME140.dll` is missing, install the [Visual C++ runtime](https://aka.ms/vc14/vc_redist.x64.exe).

## Direct Binary Install

```bash
# Download the latest GitHub CLI to the current directory
curl -L https://github.com/alshdavid/packages/releases/download/gh-latest/gh-linux-amd64.tar.gz | tar -xzf - -C .
./gh --version
```

Files are named `{package}-{os}-{arch}.{format}`. Most packages support `linux-amd64`, `linux-arm64`, `macos-arm64` and `windows-amd64`, as `.tar.gz`, `.tar.xz` or `.zip`. See [all releases](https://github.com/alshdavid/packages/releases).

## Services

### Bifrost Service

`bifrost` includes a `systemd` service, which is off until you enable it. Bifrost asks for the setup token when you create the first admin account.

```bash
sudo mkdir -p /var/lib/bifrost
echo "BIFROST_SETUP_TOKEN=$(openssl rand -hex 20)" | sudo tee /var/lib/bifrost/bifrost.env
sudo systemctl enable --now bifrost
```

Then open http://localhost:8080. Its config and data are in `/var/lib/bifrost`. To change the address, set `BIFROST_HOST` or `BIFROST_PORT` in `bifrost.env` and run `sudo systemctl restart bifrost`.

### Sail Proxy Service

`sail-proxy-rs` includes a `systemd` service on Linux, which is off until you enable it.

```bash
sudo systemctl enable --now sail-proxy-rs
```

Then point an OpenAI-compatible client at http://localhost:9090/v1, with your Sail API key. The service only accepts local connections by default. To accept them from other machines, set the address and restart it:

```bash
echo "SAIL_PROXY_ADDRESS=0.0.0.0:9090" | sudo tee /etc/sail-proxy-rs.env
sudo systemctl restart sail-proxy-rs
```

### Spark Service

`spark` includes a `systemd` service on Linux, which is off until you enable it. It needs the admin account of a Bifrost server, by default the [Bifrost service](#bifrost-service) on the same machine.

```bash
sudo install -d -m 0700 /etc/spark
sudo install -m 0600 /dev/null /etc/spark/env
sudo tee /etc/spark/env >/dev/null <<'EOF'
SPARK_BIFROST_ADMIN_USERNAME=admin
SPARK_BIFROST_ADMIN_PASSWORD=change-me
EOF
sudo systemctl enable --now spark
```

Spark listens on http://localhost:8792 and doesn't sign users in. It trusts the `X-Forwarded-Email` header, so put a [proxy that signs users in](https://github.com/alshlabs/spark/blob/main/DEPLOY.md#6-sign-in-and-nginx) in front of it, and let nothing else reach it. To try it without a proxy, set `SPARK_DEBUG_USER_EMAIL=you@example.com`, which makes every request that user.

Models and tools are set in `/etc/spark/config.yml` ([example](https://github.com/alshlabs/spark/blob/main/config.example.yml)). Without it, Spark offers no models. To change the addresses, set `SPARK_BIFROST_URL`, `SPARK_ADDRESS` or `SPARK_PORT` in `/etc/spark/env`. After any change, run `sudo systemctl restart spark`.

Chats, and the key that encrypts the tokens users save, are in `/var/lib/spark`.

## References

- Pages URL: [https://alshdavid.github.io/packages](https://alshdavid.github.io/packages)
