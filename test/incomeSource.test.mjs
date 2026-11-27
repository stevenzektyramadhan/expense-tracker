import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import test from "node:test";
import vm from "node:vm";

import { parseFinanceDate, parsePositiveAmount, validateTextLength } from "../src/lib/financeValidation.mjs";

for (const [method, path] of [["POST", "../src/app/api/incomes/route.js"], ["PUT", "../src/app/api/incomes/[id]/route.js"]]) {
  test(`Given ${method} income, When source is empty or bounded, Then it remains optional and limited to 150 characters`, async () => {
    let savedSource;
    const allowance = { id: "allowance-1", amount: 100, remaining: 100 };
    const tx = {
      allowances: {
        findFirst: async () => allowance,
        update: async () => allowance,
      },
      additional_incomes: {
        findFirst: async () => ({ id: "income-1", allowance_id: allowance.id, amount: 100, date: new Date("2026-11-15T12:00:00Z") }),
        create: async ({ data }) => { savedSource = data.source; return data; },
        update: async ({ data }) => { savedSource = data.source; return data; },
      },
    };
    const code = (await readFile(new URL(path, import.meta.url), "utf8"))
      .replace(/import\s+[\s\S]*?\s+from\s+"[^"]+";\s*/g, "")
      .replaceAll("export async function", "async function");
    const context = vm.createContext({
      Response, URL, Date, console, parseFinanceDate, parsePositiveAmount, validateTextLength,
      findOrCreateAllowanceForPeriod: async () => ({ allowance }),
      requireAuthenticatedUser: async () => ({ user: { id: "user-1" }, authMethod: "bearer" }),
      requireAllowedMutationOrigin: () => null,
      prisma: { $transaction: async (callback) => callback(tx) },
      transactionOptions: {},
    });
    const handler = vm.runInContext(`${code}\n${method}`, context);

    for (const source of ["", "   ", null, undefined, "x".repeat(150)]) {
      const response = await handler({ json: async () => ({ amount: 100, date: "2026-11-15T12:00:00Z", source }) }, { params: { id: "income-1" } });
      assert.equal(response.status, 200);
      assert.equal(savedSource, typeof source === "string" && source.trim() ? source : null);
    }

    const response = await handler({ json: async () => ({ amount: 100, date: "2026-11-15T12:00:00Z", source: "x".repeat(151) }) }, { params: { id: "income-1" } });
    assert.equal(response.status, 400);
    assert.equal((await response.json()).error, "Sumber pendapatan maksimal 150 karakter");
  });
}
