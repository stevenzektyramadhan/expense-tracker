import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { predictCategory } from "../src/lib/ml/categoryModel.mjs";
import { normalizeExpenseText } from "../src/lib/ml/textNormalize.mjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const model = JSON.parse(
  readFileSync(join(__dirname, "../public/ml/category-model.v1.json"), "utf8"),
);
const fixture = JSON.parse(
  readFileSync(join(__dirname, "./fixtures/ml-test-vectors.json"), "utf8"),
);

test("predictCategory matches Python test vectors within 1e-6", () => {
  assert.ok(Array.isArray(fixture.vectors) && fixture.vectors.length > 0);

  for (const vector of fixture.vectors) {
    assert.equal(normalizeExpenseText(vector.input), vector.normalized);

    const result = predictCategory(vector.input, model);
    assert.equal(
      result.category,
      vector.expectedCategory,
      `Category mismatch for "${vector.input}"`,
    );
    assert.equal(
      result.topCategory,
      vector.expectedTopCategory,
      `Top category mismatch for "${vector.input}"`,
    );
    assert.ok(
      Math.abs(result.confidence - vector.expectedConfidence) <= 1e-6,
      `Confidence drift for "${vector.input}": got ${result.confidence}, expected ${vector.expectedConfidence}`,
    );

    for (const [cls, expectedProb] of Object.entries(vector.expectedProbs)) {
      const actualProb = result.probs[cls];
      assert.ok(
        Math.abs(actualProb - expectedProb) <= 1e-6,
        `Prob drift for "${vector.input}" (${cls}): got ${actualProb}, expected ${expectedProb}`,
      );
    }
  }
});

test("predictCategory prioritizes exact normalized user history over global model", () => {
  const userHistory = [
    { description: "Warung Bu Siti", category: "Makanan" },
    { description: "Warung Bu Siti", category: "Makanan" },
  ];

  const result = predictCategory("warung bu siti 15.000", model, { userHistory });
  assert.equal(result.category, "Makanan");
  assert.equal(result.source, "history");
  assert.equal(result.confidence, 1);
});

test("predictCategory returns none safely when model is missing or input is empty", () => {
  const missingModel = predictCategory("nasi padang", null);
  assert.equal(missingModel.category, null);
  assert.equal(missingModel.source, "none");

  const emptyInput = predictCategory("   ", model);
  assert.equal(emptyInput.category, null);
  assert.equal(emptyInput.source, "none");
});
