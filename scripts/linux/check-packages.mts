// Fails when a tool this repo mirrors has no entry in packaging/packages.json
import * as fs from "node:fs";
import * as path from "node:path";
import { ROOT, loadPackages } from "./packages.mts";

const packages = loadPackages();
const errors: Array<string> = [];

const names = packages.map((pkg) => pkg.name);
if (new Set(names).size !== names.length) errors.push("Duplicate package name");
for (const pkg of packages) {
  if (!/^[a-z0-9][a-z0-9+.-]+$/.test(pkg.name)) {
    errors.push(`${pkg.name}: not a valid Debian package name`);
  }
  if (
    pkg.service &&
    !fs.existsSync(path.join(ROOT, "packaging", "services", pkg.service))
  ) {
    errors.push(`${pkg.name}: ${pkg.service} is not in packaging/services`);
  }
  // These names belong to the operating system
  if (/^python[0-9.]*$/.test(pkg.name)) errors.push(`${pkg.name}: reserved`);
}

for (const file of fs.readdirSync(path.join(ROOT, "scripts"))) {
  if (!/^pkg_.*\.bash$/.test(file)) continue;
  const text = fs.readFileSync(path.join(ROOT, "scripts", file), "utf8");
  const mirror = text.match(/^PACKAGE="(.+)"$/m)?.[1];
  if (!mirror) errors.push(`${file}: no PACKAGE found`);
  else if (!packages.some((pkg) => pkg.mirror === mirror)) {
    errors.push(`${file}: "${mirror}" is not in packaging/packages.json`);
  }
}

for (const error of errors) console.error(`ERROR: ${error}`);
process.exit(errors.length ? 1 : 0);
