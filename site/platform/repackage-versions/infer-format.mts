import semver from "semver";
import type { ArchiveFormat } from "../types.mts";

export function inferArchiveFormat(url: string): ArchiveFormat {
  if (url.endsWith(".tar.gz")) {
    return "tar.gz";
  }
  if (url.endsWith(".tar.xz")) {
    return "tar.xz";
  }
  if (url.endsWith(".zip")) {
    return "zip";
  }
  throw new Error(`Cannot infer archive type from url: ${url}`);
}

export function sortEntries(a: string, b: string) {
  try {
    const semverA = tryParseSemver(a);
    const semverB = tryParseSemver(b);

    if (semverA && semverB) {
      return semver.compareBuild(semverA, semverB);
    } else if (semverA) {
      return -1;
    } else if (semverB) {
      return 1;
    } else {
      return a.localeCompare(b);
    }
  } catch (e) {
    return a.localeCompare(b);
  }
}

/// 1.12.0-4 is 1.12.0 in version 4 of its wrapper. Semver would read that as a
/// prerelease, older than 1.12.0, so make it build metadata.
function parseVersion(str: string): semver.SemVer | null {
  return semver.parse(str.replace(/^(v?\d+\.\d+\.\d+)-(\d+)$/, "$1+$2"));
}

export function tryParseSemver(str: string): semver.SemVer | undefined {
  const result = parseVersion(str);
  if (result) {
    return result;
  }
  const [, version] = str.split("-");
  const result2 = semver.parse(version);
  if (result2) {
    return result2;
  }
  return undefined;
}

/// A "whole" version is a stable release: 1.2.3, v1.2.3 or 1.2.3-4 for a tool in
/// a wrapper. Anything else (1.2.3-alpha.1, 1.2.3.4, nightly) is not.
export function isWholeVersion(str: string): boolean {
  const parsed = parseVersion(str.replace(/^v/, ""));
  return !!parsed && parsed.prerelease.length === 0;
}
