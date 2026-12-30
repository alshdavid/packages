// Prints one line of JSON for each package, saying which files are missing from
// its release. Pass package names to limit the list.
import {
  ARCHES,
  FORMATS,
  fetchReleases,
  fileName,
  isStable,
  loadPackages,
  releasedVersions,
  type Package,
  type Release,
} from "./packages.mts";

function currentVersion(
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

function resolve(pkg: Package, releases: Array<Release>) {
  const version = currentVersion(pkg, releases);
  if (!version || !isStable(version)) {
    return { name: pkg.name, skip: `${version} is not a stable version` };
  }

  const tag = `${pkg.mirror}-${version}`;
  const release = releases.find((release) => release.tag_name === tag);
  if (!release) throw new Error(`Release ${tag} not found`);

  const missing = [];
  const broken = [];
  for (const format of FORMATS) {
    for (const arch of ARCHES) {
      const file = fileName(pkg, version, pkg.release, format, arch);
      const asset = release.assets.find((asset) => asset.name === file);
      if (asset?.state === "uploaded") continue;
      if (asset) broken.push({ id: asset.id, name: asset.name });
      missing.push({ format, arch, file });
    }
  }

  const archives: Record<string, { url: string; sha256: string }> = {};
  for (const arch of new Set(missing.map((entry) => entry.arch))) {
    const name = `${tag}-linux-${arch}.tar.xz`;
    const asset = release.assets.find((asset) => asset.name === name);
    if (asset?.state !== "uploaded" || !asset.digest?.startsWith("sha256:")) {
      throw new Error(`${name} is missing or has no sha256 digest`);
    }
    archives[arch] = {
      url: asset.browser_download_url,
      sha256: asset.digest.slice("sha256:".length),
    };
  }

  return {
    name: pkg.name,
    tag,
    version,
    date: release.created_at,
    missing,
    broken,
    archives,
    licenseUrls: (pkg.licenseUpstream ?? []).map(
      (file) =>
        `https://raw.githubusercontent.com/${pkg.repo}/${pkg.tag!.replace("{version}", version)}/${file}`,
    ),
    prepare: pkg.prepare,
    series: "series" in pkg.version ? pkg.version.series : undefined,
    test: pkg.test,
  };
}

const packages = loadPackages();
const names = process.argv.slice(2);
for (const name of names) {
  if (!packages.some((pkg) => pkg.name === name)) {
    throw new Error(`Unknown package: ${name}`);
  }
}

const releases = await fetchReleases();
for (const pkg of packages) {
  if (names.length && !names.includes(pkg.name)) continue;
  let line;
  try {
    line = resolve(pkg, releases);
  } catch (error) {
    // Report it, so that the other packages are still built
    line = { name: pkg.name, error: String(error) };
  }
  console.log(JSON.stringify(line));
}
