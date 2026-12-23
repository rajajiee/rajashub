// Build: gabungkan src/*.lua jadi SATU file, buat rilis permanen, dan tulis loader.lua.
//   node build.mjs
// Hasil:
//   dist/RajaSHub.lua        bundle terbaru (untuk tes / loader-local.lua)
//   releases/<hash>/main.lua         rilis permanen (nama folder = sidik jari isi, tidak pernah ketimpa)
//   loader.lua                       di-loadstring dari GitHub; berisi ukuran + checksum
import { readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
import { createHash } from "node:crypto";

const pkg = JSON.parse(readFileSync("package.json", "utf8"));
const { user, repo, branch } = pkg.github;
const BASE = `https://raw.githubusercontent.com/${user}/${repo}/${branch}/`;
const modules = JSON.parse(readFileSync("modules.json", "utf8"));
const read = (n) => readFileSync(`src/${n}.lua`, "utf8").replace(/\s+$/, "");

// Adler-32, harus sama persis dengan versi Lua di loader.
function adler32(text) {
  let a = 1, b = 0;
  for (const byte of Buffer.from(text, "utf8")) { a = (a + byte) % 65521; b = (b + a) % 65521; }
  return b * 65536 + a;
}
const hash = (t) => createHash("sha1").update(t).digest("hex").slice(0, 20);
const size = (t) => Buffer.byteLength(t, "utf8");

// 1) Bundle (1 file)
let main = read("_header") + "\n";
for (const name of modules) {
  main += `\n__MODULES[${JSON.stringify(name)}] = function()\n${read(name)}\nend\n`;
}
main += `\n-- Entry Point\nreturn (function()\n${read("Main")}\nend)()\n`;
mkdirSync("dist", { recursive: true });
writeFileSync("dist/RajaSHub.lua", main);

// 2) Rilis permanen
const release = hash(main);
const path = `releases/${release}/main.lua`;
if (existsSync(path)) {
  if (readFileSync(path, "utf8") !== main) throw new Error(`${path} sudah ada dengan isi berbeda`);
} else {
  mkdirSync(`releases/${release}`, { recursive: true });
  writeFileSync(path, main);
}

// 3) Loader
const loader = readFileSync("loader.template.lua", "utf8")
  .replace("__VERSION__", pkg.version)
  .replace("__BASE__", JSON.stringify(BASE))
  .replace("__RELEASE__", JSON.stringify(release))
  .replace("__FILE__", `{ path = ${JSON.stringify(path)}, size = ${size(main)}, sum = ${adler32(main)} }`);
writeFileSync("loader.lua", loader);

console.log(`v${pkg.version} rilis ${release} | ${size(main)} byte | ${modules.length} modul`);
console.log(`Executor: loadstring(game:HttpGet("${BASE}loader.lua"))()`);
if (user === "USERNAME") console.log("PERINGATAN: isi github.user di package.json, lalu build ulang.");
