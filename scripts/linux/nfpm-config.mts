// Prints the nfpm config for one package file. JSON is valid YAML.
//
//   nfpm-config.mts <package> <version> <deb|rpm> <amd64|arm64> <source dir> <work dir>
import * as child_process from "node:child_process";
import * as fs from "node:fs";
import * as path from "node:path";
import {
  ROOT,
  linuxVersion,
  loadPackages,
  type Arch,
  type Format,
  type Package,
} from "./packages.mts";

const [name, fullVersion, format, arch, srcDir, workDir] = process.argv.slice(
  2,
) as [string, string, Format, Arch, string, string];

const found = loadPackages().find((entry) => entry.name === name);
if (!found) throw new Error(`Unknown package: ${name}`);
const pkg: Package = found;
const { version, release } = linuxVersion(pkg, fullVersion);

/// Which package provides each library. An unknown library stops the build,
/// because the package would install but not run.
const LIBRARIES: Record<string, Record<Format, string>> = {
  "libatomic.so.1": { deb: "libatomic1", rpm: "libatomic" },
  "libcrypt.so.1": { deb: "libcrypt1", rpm: "libxcrypt-compat" },
  "libgcc_s.so.1": { deb: "libgcc-s1", rpm: "libgcc" },
  "libncursesw.so.6": { deb: "libncursesw6", rpm: "ncurses-libs" },
  "libstdc++.so.6": { deb: "libstdc++6", rpm: "libstdc++" },
};
const GLIBC = /^(ld-linux-.*|lib(c|m|dl|rt|util|pthread|resolv))\.so\.[0-9]+$/;

function glob(pattern: string): Array<string> {
  const matches = fs.globSync(pattern, { cwd: srcDir }).sort();
  if (matches.length === 0) throw new Error(`Nothing matches ${pattern}`);
  return matches;
}

function readelf(...args: Array<string>): string {
  return child_process.execFileSync("readelf", args, {
    encoding: "utf8",
    maxBuffer: 1 << 28,
    env: { ...process.env, LC_ALL: "C" },
  });
}

function dependencies(): Array<string> {
  const machine = arch === "amd64" ? "X86-64" : "AArch64";
  const files = pkg.elf
    .flatMap(glob)
    .filter((file) => fs.lstatSync(path.join(srcDir, file)).isFile());
  const bundled = new Set(files.map((file) => path.basename(file)));

  const depends = new Set<string>();
  let glibc = [0, 0];
  for (const file of files) {
    const target = path.join(srcDir, file);
    if (
      !readelf("-hW", target)
        .match(/Machine:.*/)?.[0]
        .includes(machine)
    ) {
      throw new Error(`${file} is not an ${arch} binary`);
    }
    for (const [, library] of readelf("-dW", target).matchAll(
      /\(NEEDED\).*\[(.*)\]/g,
    )) {
      if (bundled.has(path.basename(library))) continue;
      if (GLIBC.test(library)) {
        if (glibc[0] === 0) glibc = [2, 17];
        continue;
      }
      if (!LIBRARIES[library]) throw new Error(`${file} needs ${library}`);
      depends.add(LIBRARIES[library][format]);
    }
    for (const [, major, minor] of readelf("-VW", target).matchAll(
      /GLIBC_([0-9]+)\.([0-9]+)/g,
    )) {
      const needs = [Number(major), Number(minor)];
      if (needs[0] > glibc[0] || (needs[0] === glibc[0] && needs[1] > glibc[1]))
        glibc = needs;
    }
  }
  if (glibc[0] > 0) {
    const minimum = glibc.join(".");
    depends.add(
      format === "deb" ? `libc6 (>= ${minimum})` : `glibc >= ${minimum}`,
    );
  }
  return [...depends].sort();
}

function contents(): Array<object> {
  const entries: Array<object> = [];
  const add = (src: string, dst: string) => {
    const stat = fs.lstatSync(src);
    if (stat.isSymbolicLink()) {
      entries.push({ src: fs.readlinkSync(src), dst, type: "symlink" });
    } else if (stat.isDirectory()) {
      entries.push({ src, dst, type: "tree" });
    } else {
      const mode = stat.mode & 0o111 ? 0o755 : 0o644;
      entries.push({ src, dst, file_info: { mode } });
    }
  };

  for (const content of pkg.contents) {
    if (content.format && content.format !== format) continue;
    if (content.link) {
      entries.push({ src: content.link, dst: content.dst, type: "symlink" });
    } else if (content.dst.endsWith("/")) {
      for (const file of glob(content.src!)) {
        add(path.join(srcDir, file), content.dst + path.basename(file));
      }
    } else {
      add(path.join(srcDir, content.src!), content.dst);
    }
  }

  if (pkg.service) {
    add(
      path.join(ROOT, "packaging", "services", pkg.service),
      `/usr/lib/systemd/system/${pkg.service}`,
    );
  }

  const docs = `/usr/share/doc/${pkg.name}`;
  for (const file of pkg.licenseFiles ?? []) {
    add(path.join(srcDir, file), `${docs}/${path.basename(file)}`);
  }
  for (const file of pkg.licenseUpstream ?? []) {
    add(path.join(workDir, "licenses", file), `${docs}/${file}`);
  }
  if (pkg.tag) {
    const source = path.join(workDir, "SOURCE");
    const tag = pkg.tag.replace("{version}", version);
    fs.writeFileSync(
      source,
      `Source code: https://github.com/${pkg.repo}/tree/${tag}\n`,
    );
    add(source, `${docs}/SOURCE`);
  }
  if (pkg.managedBy) {
    const marker = path.join(workDir, `managed-by-${format}`);
    const command =
      format === "deb"
        ? `sudo apt update && sudo apt install --only-upgrade ${pkg.name}`
        : `sudo dnf upgrade --refresh ${pkg.name}`;
    fs.writeFileSync(marker, `${command}\n`);
    // rpm only removes folders that the package lists
    entries.push({ dst: `/usr/share/${pkg.name}`, type: "dir" });
    add(marker, `/usr/share/${pkg.name}/managed-by`);
  }
  return entries;
}

function script(file?: string): string | undefined {
  if (!file) return undefined;
  const series = "series" in pkg.version ? pkg.version.series : "";
  const text = fs.readFileSync(
    path.join(ROOT, "packaging", "scripts", file),
    "utf8",
  );
  const target = path.join(workDir, file);
  fs.writeFileSync(
    target,
    text
      .replaceAll("@SERIES@", series)
      .replaceAll("@SERVICE@", pkg.service ?? ""),
  );
  return target;
}

if (pkg.service && pkg.postremove) {
  throw new Error("A package with a service can't have its own postremove");
}
const serviceScript = (step: string) =>
  script(pkg.service && `service-${step}.sh`);

const relations = (value?: Partial<Record<Format, Array<string>>>) =>
  value?.[format]?.map((entry) => entry.replace("{version}", version));

console.log(
  JSON.stringify(
    {
      name: pkg.name,
      arch,
      platform: "linux",
      version,
      version_schema: "none",
      release,
      epoch: pkg.epoch?.[format]?.toString(),
      section: "utils",
      maintainer: "alshdavid <alshdavid@users.noreply.github.com>",
      vendor: "alshdavid",
      description: pkg.description,
      homepage: pkg.homepage,
      license: pkg.license,
      disable_globbing: true,
      depends: [...dependencies(), ...(relations(pkg.depends) ?? [])],
      provides: relations(pkg.provides),
      conflicts: relations(pkg.conflicts),
      replaces: relations(pkg.replaces),
      contents: contents(),
      scripts: {
        preinstall: script(pkg.preinstall),
        postinstall: serviceScript("postinstall"),
        preremove: serviceScript("preremove"),
        postremove: script(pkg.postremove) ?? serviceScript("postremove"),
      },
      deb: { compression: "zstd" },
      rpm: {
        compression: "zstd",
        scripts: { posttrans: script(pkg.posttrans) },
        signature: { key_file: process.env.SIGNING_KEY },
      },
    },
    null,
    2,
  ),
);
