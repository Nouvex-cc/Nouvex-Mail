// SPDX-License-Identifier: Apache-2.0
import { expect, test } from "bun:test";
import { stack } from "./stacks";
import cases from "./stacks.fixture.json";

// apps/apple/NouvexTests/StackTests.swift runs the same cases, so every client stacks the same mail.
for (const c of cases)
	test(c.name, () => {
		const rows = c.rows.map((r) => ({ ...r, at: Date.parse(r.at), starred: "starred" in r && !!r.starred }));
		expect(stack(rows, (r) => r).map((g) => g.map((r) => r.id))).toEqual(c.want);
	});
