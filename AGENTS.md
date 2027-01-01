# Package Mirrors: guide for contributors and agents

This repo mirrors command line tools and publishes them through `apt`, `dnf`, `brew`, `scoop` and direct downloads. One GitHub Actions workflow does everything. There is no server.

`README.md` is for people installing packages. This file is for people changing the repo.

## Rules

- **Pushing to `main` publishes.** Each push starts the live workflow. Ask the owner before pushing, and work on `main` directly unless told otherwise.
- **Never print, commit or upload the private signing key.** It exists only as the `LINUX_REPO_GPG_KEY` secret in the `linux-packages` environment. `packaging/alshdavid.asc` is the public key.
- **Ask before deleting or replacing published releases or assets.** Repository metadata and manifests point at them by checksum.
- **Don't edit generated files by hand:** `Formula/`, `Aliases/` and `bucket/`. The workflow overwrites them. Change `packaging/packages.json` or the generators instead.
- **Pull before you push.** The workflow commits to `main` too.
- **Keep line endings.** `README.md` and `.github/workflows/static.yml` use CRLF.

## How it works

`.github/workflows/static.yml` runs every hour, on each push to `main`, and by hand. Only one run happens at a time.

```
repackage                  download new upstream versions, repack them
  publish-github-release   create the release {tool}-{version}
    release-latest         refresh {tool}-latest and nodejs-lts
      build-linux-packages   add .deb and .rpm files to the release
        publish-apt            signed apt metadata
        publish-dnf            signed dnf metadata
          publish-pages          deploy the website, with that metadata
      generate-brew          write formulae
        publish-brew           commit them to main
      generate-scoop         write manifests
        publish-scoop          commit them to main
```

- Jobs skip work that is already done, so an hourly run with nothing new only redeploys the website.
- One package failing to build doesn't stop the other Linux packages. A failing `scripts/pkg_*.bash` does stop the whole run.
- `brew` and `scoop` failures don't affect the other jobs.
- Commits made by the workflow don't start another run.

### Releases hold everything

| Release | Contents |
| --- | --- |
| `just-1.60.0` | Archives for each platform, `meta.json`, and the `.deb` and `.rpm` files |
| `just-latest` | Copies of the newest stable archives, without the version in their names |
| `nodejs-lts` | The same, for the newest LTS version of Node.js |
| `apt`, `dnf` | The newest two copies of the signed repository metadata |

Archives are named `{tool}-{version}-{os}-{arch}.tar.gz`:

- `os` is `linux`, `macos` or `windows`, and `arch` is `amd64` or `arm64`. macOS is arm64 only.
- `tar.gz` is the only format, for every platform and package manager. Older releases also have `.tar.xz` and `.zip` files. Don't use `.zip`, as `vacpack` replaces symlinks with copies in it, which breaks tools such as `npm`.

`pi` and `claude-code` are wrappers from `alshlabs/binutils` with the tool inside. Their version is the tool's, then the patch version of the wrapper, so a new version of either is published: `1.12.0-4` is Pi 1.12.0 in wrapper 0.0.4. The second number is also the release number of the `.deb` and `.rpm` files, so these packages have no `release` in `packages.json`.

A release's notes must be empty or JSON like `{"package":"just","version":"1.60.0"}`. The website build parses them, so any other text breaks it.

### How each package manager is served

| | Metadata | Packages |
| --- | --- | --- |
| `apt` | GitHub Pages, `/apt` | Releases, through `mirrors.txt` |
| `dnf` | GitHub Pages, `/rpm` | Releases |
| `brew` | `Formula/` and `Aliases/` on `main` | Releases |
| `scoop` | `bucket/` on `main` | Releases |

- `apt` and `dnf` can replace the distro's package of the same name.
- `brew` and `scoop` never compare versions between sources, so users must give the full name, such as `alshdavid/gh`.
- `.deb` and `.rpm` packages are installed and run in containers before upload, on amd64 only.
- `brew` and `scoop` packages are published **without being tested**. The macOS and Windows jobs are commented out in `static.yml`, with notes on how to bring them back.

## Where things are

| Path | Purpose |
| --- | --- |
| `scripts/pkg_*.bash` | One per tool: download, unpack, repack |
| `scripts/platform/` | Helpers, including Node.js and Python version lists and `publish-files.bash`, which commits generated files |
| `packaging/packages.json` | How every tool is packaged, for all package managers |
| `packaging/scripts/` | Install scripts for Linux packages, and `prepare` scripts |
| `packaging/services/` | `systemd` units for Linux packages |
| `scripts/linux/packages.mts` | The `Package` type, which documents every field, and shared code |
| `scripts/linux/` | Building `.deb` and `.rpm` files, and `apt` and `dnf` metadata |
| `scripts/brew/`, `scripts/scoop/` | Generators and tests |
| `site/cmd/` | Creating releases, `-latest` releases and the website. `site/bin/` runs them |
| `testing/` | Install a package from the live repositories |

`tmp`, `tmp.*`, `build`, `binaries` and `dist` are ignored by git.

## Add a package

This example adds a tool called `mytool`.

### 1. Mirror it

1. Copy the script of a similar tool to `scripts/pkg_mytool.bash`. `pkg_just.bash` is a good start.
   - Set `PACKAGE="mytool"` on its own line, as a check reads it.
   - Set `REPO`, and check how upstream names its tags and files.
   - Put the program at the top of the archive. Use `--strip-components 1` if upstream wraps it in a folder.
   - Make sure Linux and macOS programs are executable.
   - Keep the `gh-release-exists` check, the archive names and `meta.json` as they are.
   - Linux needs both `amd64` and `arm64`. Prefer static (`musl`) builds. Leave out macOS or Windows if upstream has no build.
2. Add a step to the `repackage` job in `.github/workflows/static.yml`:

   ```yaml
         - name: pkg_mytool
           run: bash ./scripts/pkg_mytool.bash
   ```

3. Add `"mytool"` to the `latest` list in `site/cmd/republish-latest.mts`. Without this there is no `mytool-latest` release, and packaging fails.

Run the script to try it. It needs `gh`, `jq`, `wget` and [`vacpack`](https://github.com/alshlabs/binutils), and publishes nothing:

```bash
bash scripts/pkg_mytool.bash
tar -tf binaries/mytool-*/mytool-*-linux-amd64.tar.gz
```

### 2. Describe the package

Add an entry to `packaging/packages.json`:

```json
{
  "name": "mytool",
  "mirror": "mytool",
  "version": { "release": "mytool-latest" },
  "release": 1,
  "description": "What it does, in a few words",
  "homepage": "https://github.com/owner/mytool",
  "repo": "owner/mytool",
  "tag": "v{version}",
  "license": "MIT",
  "licenseUpstream": ["LICENSE"],
  "contents": [{ "src": "mytool", "dst": "/usr/bin/mytool" }],
  "elf": ["mytool"],
  "test": "mytool --version"
}
```

- `tag` is upstream's tag format. It is used to fetch licences and link to the source.
- `license` is an SPDX name. Use `licenseFiles` if the licence is in the archive, or `licenseUpstream` to fetch it from the upstream repo. Use `LicenseRef-None` if there is no licence.
- `elf` lists the Linux programs to inspect for dependencies. If the build stops with `needs lib….so`, add the library to `LIBRARIES` in `scripts/linux/nfpm-config.mts`.
- `test` must exit with 0. It runs in `bash` on Linux and macOS, and in PowerShell on Windows. Set `brew.test` or `scoop.test` if a platform needs a different command.

A tool with one program per platform usually needs nothing else. Otherwise:

| Need | Use | Example |
| --- | --- | --- |
| A whole folder on Linux | `contents` with `src: "."` into `/opt/alshdavid/…`, and `link` entries | `go` |
| A whole folder on macOS | `brew.commands` | `go` |
| A different formula name | `brew.name`. The package name becomes an alias | `nodejs` |
| Several commands on Windows, or another command name | `scoop.bin` | `go`, `python3.13-standalone` |
| Data that survives Windows upgrades | `scoop.path`, `scoop.persist`, `scoop.postInstall` | `nodejs` |
| A program that needs `VCRUNTIME140.dll` | `scoop.vcredist: true` | `hyperfine` |
| A Linux dependency that `elf` can't detect, such as `ca-certificates` | `depends` | `git-ai` |
| A clash with a distro package | `conflicts`, `replaces`, `provides` | `nodejs` |
| A `systemd` service | `service`, and a unit in `packaging/services/` | `bifrost` |
| A tool that can update itself, if it looks for `managed-by` | `managedBy: true` | `spark`, `vacpack` |
| A tool that is only for Linux | `linuxOnly: true` | `bifrost` |
| Several version series at once | `version: { "series": "3.13" }` | `python3.13-standalone` |

Services are installed but not enabled. An upgrade restarts one only if it is running, and removing the package stops and disables it but keeps its data. The scripts for this are `packaging/scripts/service-*.sh`. Container tests have no `systemd`, so test the service itself before publishing.

Never name a package `python3` or `python3.X`. Those belong to the operating system.

### 3. List it

Add the package to the table in `README.md`, with a ✅ for each platform it is available on.

### 4. Check it

```bash
npm install
npm run check
```

This checks types, and that every `PACKAGE` in `scripts/pkg_*.bash` is in `packages.json`. It doesn't check the workflow step or the `latest` list.

### 5. Publish it

The packaging code reads published releases, so formulae, manifests and Linux packages can't be built until the tool has been mirrored. As `brew` and `scoop` aren't tested automatically, publish in two steps:

1. Push step 1 on its own. The workflow creates the releases. `npm run check` fails until step 2 is in place, which is expected.
2. Add steps 2 and 3, test them as shown below, then push.

After the run, check that it is live:

```bash
testing/apt.bash mytool
testing/dnf.bash mytool
testing/brew.bash mytool     # needs an Apple Silicon Mac
testing/scoop.ps1 mytool     # needs Windows with Scoop
```

## Test locally

These read public releases and publish nothing. The token only avoids GitHub's rate limit.

```bash
export GITHUB_TOKEN="$(gh auth token)"

# Formulae and manifests. Prints the names of those that changed
rm -rf tmp.brew tmp.scoop
node scripts/brew/generate-formulae.mts ./tmp.brew
node scripts/scoop/generate-manifests.mts ./tmp.scoop
```

Linux packages need `podman`, `jq`, `readelf` and a signing key. Use a throwaway key, never the real one:

```bash
export GNUPGHOME="$(mktemp -d)"
gpg --batch --passphrase '' --quick-generate-key test default default never
gpg --armor --export-secret-keys > "$GNUPGHOME/private.asc"
gpg --armor --export > "$GNUPGHOME/public.asc"

SIGNING_KEY="$GNUPGHOME/private.asc" PUBLIC_KEY="$GNUPGHOME/public.asc" \
  bash scripts/linux/build-packages.bash mytool
```

The packages are left in `build/linux/out`. Nothing is built if the release already has them. Never add `--upload` by hand.

After changing the workflow, run [`actionlint`](https://github.com/rhysd/actionlint).

## Common changes

- **Repackage the same version for Linux:** raise `release` in `packages.json`. Published `.deb` and `.rpm` files are never replaced. `pi` and `claude-code` need a new wrapper release instead.
- **Change a formula without a new version:** raise `brew.revision`, so that users get the change.
- **A bad archive:** scripts skip versions that have a release, so fixing the script only affects new versions. Replacing a published one needs the owner's approval.
- **Remove a package:** remove its script, workflow step, `latest` entry, `packages.json` entry and README row. Delete its files from `Formula/`, `Aliases/` and `bucket/` as well, because the generators never delete anything.
- **Prereleases:** they are mirrored if the script selects them, but only `X.Y.Z` versions, and `X.Y.Z-N` for wrapped tools, become `-latest` or packages.
