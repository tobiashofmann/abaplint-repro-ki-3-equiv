// Calls each static method of the repro class and compares its result with the expected value
// (the behaviour of an SAP system). Exits with 1 while any result differs.
import { readFileSync } from "node:fs";

const { className, cases } = JSON.parse(readFileSync(new URL("./cases.json", import.meta.url), "utf8"));
try {
  await import("../output/init.mjs");
} catch (err) {
  // The generated JavaScript may not even load (e.g. a SyntaxError); report that as the result.
  console.log(`FAIL  loading the transpiled code: ${err?.constructor?.name ?? "Error"}: ${err?.message ?? err}`);
  console.log(`\n${cases.length} of ${cases.length} results differ from SAP behaviour.`);
  process.exit(1);
}

let failed = 0;
for (const c of cases) {
  let actual;
  try {
    const result = await globalThis.abap.Classes[className][c.method.toLowerCase()]();
    actual = String(result.get()).trimEnd();
  } catch (err) {
    actual = `${err?.constructor?.name ?? "Error"}: ${err?.message ?? err}`;
  }
  const ok = actual === c.expected;
  if (!ok) failed++;
  console.log(`${ok ? "PASS" : "FAIL"}  ${c.method}: ${c.description}`);
  if (!ok) console.log(`      expected: ${c.expected}\n      actual:   ${actual}`);
}
console.log(failed === 0 ? "\nAll results match SAP behaviour." : `\n${failed} of ${cases.length} results differ from SAP behaviour.`);
process.exit(failed === 0 ? 0 : 1);
