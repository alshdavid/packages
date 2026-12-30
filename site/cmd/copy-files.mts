import * as fs from "node:fs";
import { Paths } from "../platform/paths.mts";

export async function main() {
  await fs.promises.cp(Paths["~/"]("assets"), Paths["~/dist/"]("assets"), {
    recursive: true,
  });
}
