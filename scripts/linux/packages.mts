import * as fs from "node:fs";
import * as path from "node:path";
import * as url from "node:url";

export const REPO = "alshdavid/packages";
export const ROOT = path.resolve(
  path.dirname(url.fileURLToPath(import.meta.url)),
  "..",
  "..",
);

export type Format = "deb" | "rpm";
export type Arch = "amd64" | "arm64";
export const FORMATS: Array<Format> = ["deb", "rpm"];
export const ARCHES: Array<Arch> = ["amd64", "arm64"];

export type Content = {
  /// Path in the archive. May be a glob, in which case `dst` ends with "/"
  src?: string;
  /// Create a symlink to this path instead of copying `src`
  link?: string;
  dst: string;
  /// Only include in this format
  format?: Format;
};

export type Package = {
  name: string;
  /// Name used by this repo's releases, eg "nodejs" for "nodejs-next"
  mirror: string;
  /// Take the version from a release's body, or the newest X.Y.Z of a series
  version: { release: string } | { series: string };
  /// Package release number. Raise it to repackage the same version. Left out
  /// for a tool in a wrapper, whose version ends with it, eg "1.12.0-4"
  release?: number;
  epoch?: Partial<Record<Format, number>>;
  description: string;
  homepage: string;
  repo: string;
  /// Upstream tag format
  tag?: string;
  license: string;
  /// Licence files in the archive
  licenseFiles?: Array<string>;
  /// Licence files to fetch from the upstream repo
  licenseUpstream?: Array<string>;
  contents: Array<Content>;
  /// Binaries that decide the package's dependencies
  elf: Array<string>;
  /// Packages it needs that its binaries don't show, eg "ca-certificates"
  depends?: Partial<Record<Format, Array<string>>>;
  provides?: Partial<Record<Format, Array<string>>>;
  conflicts?: Partial<Record<Format, Array<string>>>;
  replaces?: Partial<Record<Format, Array<string>>>;
  /// Script in packaging/scripts that edits the unpacked archive first
  prepare?: string;
  /// Scripts in packaging/scripts that run on the user's machine
  preinstall?: string;
  postremove?: string;
  /// rpm only, runs after replaced packages are gone
  posttrans?: string;
  /// Leave out of Homebrew and Scoop
  linuxOnly?: boolean;
  /// systemd unit in packaging/services. Installed, but not enabled
  service?: string;
  /// The program can update itself. Adds a file that makes it print the package
  /// manager's command instead. The program must support this
  managedBy?: boolean;
  /// Command that proves the installed package works
  test: string;
  /// How the Homebrew formula differs. Tools with single files need nothing
  brew?: {
    /// Formula name, if it can't be the package name. That becomes an alias
    name?: string;
    /// Raise it to change a formula without a new version
    revision?: number;
    dependencies?: Array<string>;
    conflicts?: Array<string>;
    /// Install the whole archive and link these commands
    commands?: Array<string>;
    /// Reason to keep the commands off PATH
    kegOnly?: string;
    /// Ruby lines to run at the end of the installation
    install?: Array<string>;
    caveats?: string;
    test?: string;
  };
  /// How the Scoop manifest differs. Tools with a single .exe need nothing
  scoop?: {
    /// Manifest name, if it isn't the package name
    name?: string;
    /// Commands to add, as a path or [path, name]
    bin?: Array<string | Array<string>>;
    /// Folders to add to PATH instead
    path?: Array<string>;
    /// Folders to keep when the package is upgraded
    persist?: Array<string>;
    /// PowerShell lines to run at the end of the installation
    postInstall?: Array<string>;
    /// Needs Microsoft's Visual C++ runtime
    vcredist?: boolean;
    notes?: string;
    /// PowerShell command that proves the installed package works
    test?: string;
  };
};

export type Asset = {
  id: number;
  name: string;
  state: string;
  digest: string | null;
  browser_download_url: string;
};

export type Release = {
  tag_name: string;
  body: string | null;
  draft: boolean;
  created_at: string;
  assets: Array<Asset>;
};

export function loadPackages(): Array<Package> {
  return JSON.parse(
    fs.readFileSync(path.join(ROOT, "packaging", "packages.json"), "utf8"),
  );
}

/// Every published release. Throws on any API error, so that callers never
/// mistake a failed request for a missing package.
export async function fetchReleases(): Promise<Array<Release>> {
  const token = process.env.GITHUB_TOKEN || process.env.GH_TOKEN;
  const releases: Array<Release> = [];
  for (let page = 1; ; page++) {
    const target = `https://api.github.com/repos/${REPO}/releases?per_page=100&page=${page}`;
    const resp = await fetch(target, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    });
    if (!resp.ok) throw new Error(`${resp.status} from ${target}`);
    const body = await resp.json();
    if (!Array.isArray(body)) throw new Error(`Unexpected reply: ${target}`);
    if (body.length === 0) return releases;
    releases.push(...body.filter((release: Release) => !release.draft));
  }
}

const STABLE = /^[0-9]+\.[0-9]+\.[0-9]+(-[0-9]+)?$/;

export function isStable(version: string): boolean {
  return STABLE.test(version);
}

export function compareVersions(a: string, b: string): number {
  const [x, y] = [a, b].map((version) => version.split(/[.-]/).map(Number));
  return (
    x[0] - y[0] || x[1] - y[1] || x[2] - y[2] || (x[3] ?? 0) - (y[3] ?? 0)
  );
}

/// Stable versions this repo has released for a package, newest first
export function releasedVersions(
  pkg: Package,
  releases: Array<Release>,
): Array<{ version: string; release: Release }> {
  const prefix = `${pkg.mirror}-`;
  return releases
    .filter((release) => release.tag_name.startsWith(prefix))
    .map((release) => ({
      version: release.tag_name.slice(prefix.length),
      release,
    }))
    .filter(
      ({ version }) =>
        isStable(version) &&
        (!("series" in pkg.version) ||
          version.startsWith(`${pkg.version.series}.`)),
    )
    .sort((a, b) => compareVersions(b.version, a.version));
}

/// The version to publish, which may not be a stable one
export function currentVersion(
  pkg: Package,
  releases: Array<Release>,
): string | undefined {
  if ("series" in pkg.version)
    return releasedVersions(pkg, releases)[0]?.version;
  const tag = pkg.version.release;
  const release = releases.find((release) => release.tag_name === tag);
  if (!release) throw new Error(`Release ${tag} not found`);
  return JSON.parse(release.body || "{}").version;
}

/// Splits a version into those of the .deb or .rpm file: version and release
export function linuxVersion(
  pkg: Package,
  fullVersion: string,
): { version: string; release: string } {
  const [version, wrapper] = fullVersion.split("-");
  const release = wrapper ?? pkg.release?.toString();
  if (!release) throw new Error(`${pkg.name} ${fullVersion} has no release`);
  return { version, release };
}

export function fileName(
  pkg: Package,
  fullVersion: string,
  format: Format,
  arch: Arch,
): string {
  const { version, release } = linuxVersion(pkg, fullVersion);
  if (format === "deb") return `${pkg.name}_${version}-${release}_${arch}.deb`;
  const rpmArch = arch === "amd64" ? "x86_64" : "aarch64";
  return `${pkg.name}-${version}-${release}.${rpmArch}.rpm`;
}
