// Prints the packages to list in a repository, as tab-separated
// tag, filename, URL and digest.
//
//   select-packages.mts <deb|rpm>
import {
  ARCHES,
  fetchReleases,
  loadPackages,
  releasedVersions,
  type Asset,
  type Format,
  type Package,
  type Release,
} from "./packages.mts";

const format = process.argv[2] as Format;
if (format !== "deb" && format !== "rpm") {
  console.error("Usage: select-packages.mts <deb|rpm>");
  process.exit(1);
}

/// Newest version with both architectures, then its highest release number
function select(
  pkg: Package,
  releases: Array<Release>,
): { tag: string; assets: Array<Asset> } | undefined {
  for (const { version: full, release } of releasedVersions(pkg, releases)) {
    const version = full.split("-")[0];
    const builds: Record<string, Array<Asset>> = {};
    for (const asset of release.assets) {
      if (asset.state !== "uploaded") continue;
      const prefix =
        format === "deb"
          ? `${pkg.name}_${version}-`
          : `${pkg.name}-${version}-`;
      if (!asset.name.startsWith(prefix)) continue;
      const match = asset.name
        .slice(prefix.length)
        .match(
          format === "deb"
            ? /^([0-9]+)_(amd64|arm64)\.deb$/
            : /^([0-9]+)\.(x86_64|aarch64)\.rpm$/,
        );
      if (match) (builds[match[1]] ??= []).push(asset);
    }
    const complete = Object.keys(builds)
      .map(Number)
      .filter((number) => builds[number].length === ARCHES.length)
      .sort((a, b) => b - a);
    if (complete.length) {
      return { tag: release.tag_name, assets: builds[complete[0]] };
    }
  }
}

const releases = await fetchReleases();
const lines = [];
for (const pkg of loadPackages()) {
  const selected = select(pkg, releases);
  if (!selected) {
    console.error(`WARNING: no complete ${format} package for ${pkg.name}`);
    continue;
  }
  for (const asset of selected.assets) {
    if (!asset.digest) throw new Error(`${asset.name} has no digest`);
    lines.push(
      [selected.tag, asset.name, asset.browser_download_url, asset.digest].join(
        "\t",
      ),
    );
  }
}
for (const line of lines) console.log(line);
