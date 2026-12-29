import { test } from "node:test";
import assert from "node:assert/strict";
import { validateAddressFormat } from "../tools.mjs";

test("accepts a well-formed US address", () => {
  const result = validateAddressFormat({
    street: "5542 Danielle Drive Suite 381", city: "West Mason", state: "ME", postalCode: "76671",
  });
  assert.equal(result.valid, true);
});

test("rejects a state that is not a USPS code", () => {
  const result = validateAddressFormat({ street: "1 Main St", city: "Springfield", state: "Maine", postalCode: "04101" });
  assert.equal(result.valid, false);
  assert.match(result.problems[0], /USPS state code/);
});

test("rejects a ZIP that is glued to the state", () => {
  const result = validateAddressFormat({ street: "05173 Heather Mill", city: "Jenniferfort", state: "WV79662", postalCode: "" });
  assert.equal(result.valid, false);
  assert.equal(result.problems.length, 2);
});
