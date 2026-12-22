// jellyqda :: dev/fuzz/js/helpers.fuzz.test.js -- property-based tests
// ("fuzzing") of the browser helpers of the app.
// Runs with: node --test "dev/fuzz/js/*.test.js"
const test = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const fc = require("fast-check");

// load the browser files into a sandbox with just enough of a browser
const www = path.join(process.env.JQ_ROOT || ".", "inst", "app", "www", "js");
const noop = () => stub;
const stub = new Proxy(noop, { get: () => stub });   // $(...).on(...) etc. do nothing
const sandbox = { window: {}, document: stub, $: stub, jQuery: stub, Shiny: stub };
vm.createContext(sandbox);
for (const f of ["01-helpers.js", "12-overlap-popover.js"]) {
  vm.runInContext(fs.readFileSync(path.join(www, f), "utf8"), sandbox, { filename: f });
}
const { jqEsc, jqCpLen, jqCpToUnit } = sandbox;

// Every second character is special: from all of Unicode alone, "<" would
// hardly ever be drawn and the test would not notice a broken jqEsc.
const special = fc.constantFrom("&", "<", ">", '"', "'", "&lt;");
const htmlText = fc.string({ unit: fc.oneof(special, fc.string({ unit: "binary", minLength: 1, maxLength: 1 })) });
const plain = { "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": '"', "&#39;": "'" };

test("jqEsc: no HTML special characters left, and the text can be read back", () => {
  fc.assert(fc.property(htmlText, (s) => {
    const out = jqEsc(s);
    assert.ok(!/[<>"']/.test(out));
    assert.strictEqual(out.replace(/&(amp|lt|gt|quot|#39);/g, (entity) => plain[entity]), s);
  }));
});

test("jqCpLen counts code points like R's nchar()", () => {
  fc.assert(fc.property(fc.string({ unit: "grapheme" }), (s) => {
    assert.strictEqual(jqCpLen(s), Array.from(s).length);
  }));
});

test("jqCpToUnit and jqCpLen are inverse: offsets never drift", () => {
  fc.assert(fc.property(fc.string({ unit: "grapheme" }), fc.nat(), (s, n) => {
    const cp = n % (jqCpLen(s) + 1);
    assert.strictEqual(jqCpLen(s.slice(0, jqCpToUnit(s, cp))), cp);
  }));
});
