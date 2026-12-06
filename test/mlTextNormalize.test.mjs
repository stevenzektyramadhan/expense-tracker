import test from "node:test";
import assert from "node:assert/strict";
import {
  extractCharWbNgrams,
  normalizeExpenseText,
} from "../src/lib/ml/textNormalize.mjs";

test("normalizeExpenseText matches Python normalization rules", () => {
  const cases = [
    ["Nasi Padang 25.000!!", "nasi padang"],
    ["Kopiiii Susu Gula Aren @Kenangan", "kopi susu gula aren kenangan"],
    ["Shopee PayLater - Beli Baju", "shopee paylater beli baju"],
    ["  GoJek   ke   Kampus  12rb ", "gojek ke kampus rb"],
    ["Enak bangeeet!!!", "enak banget"],
    ["123456 !!!", ""],
    ["", ""],
    [null, ""],
  ];

  for (const [input, expected] of cases) {
    assert.equal(normalizeExpenseText(input), expected);
  }
});

test("extractCharWbNgrams produces char_wb padded word substrings", () => {
  const ngrams = extractCharWbNgrams("kopi", 3, 4);
  assert.deepEqual(ngrams, [
    " ko",
    "kop",
    "opi",
    "pi ",
    " kop",
    "kopi",
    "opi ",
  ]);
});
