// SPDX-License-Identifier: Apache-2.0

/** What stacking needs of a conversation: its newest message's sender address, when it came, and whether it's starred. */
export type Stackable = { from: string; at: number; starred: boolean };

/** Mail from one sender that keeps coming at most this long after the one before stacks... */
export const gap = 3 * 60 * 60 * 1000;
/** ...as long as the stack doesn't cover more than this. */
export const span = 7 * 60 * 60 * 1000;

/**
 * Bundles conversations from the same sender that came in a short time, newest first in and out. Each group takes the
 * place of its newest conversation and lists its members newest first; a group of two or more is a stack, the rest are
 * conversations on their own. Starred conversations never stack. apps/apple/Nouvex/Stacks.swift does the same, both are checked
 * against stacks.fixture.json.
 */
export function stack<T>(rows: T[], of: (t: T) => Stackable): T[][] {
	const out: T[][] = [];
	// The stack each sender's mail would join next, with when its newest and its oldest member came.
	const open = new Map<string, { members: T[]; first: number; last: number }>();
	for (const row of rows) {
		const { from, at, starred } = of(row);
		const sender = from.trim().toLowerCase();
		const current = sender && !starred ? open.get(sender) : undefined;
		if (current && current.last - at <= gap && current.first - at <= span) {
			current.members.push(row);
			current.last = at;
			continue;
		}
		const members = [row];
		out.push(members);
		if (sender && !starred) open.set(sender, { members, first: at, last: at });
	}
	return out;
}
