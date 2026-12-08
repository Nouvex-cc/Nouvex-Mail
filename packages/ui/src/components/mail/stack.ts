// SPDX-License-Identifier: Apache-2.0

// A stack's conversations stay where they'll be and are uncovered from the top, exactly as far as the rows below them
// have glided away, so the first one shows first and nothing ever overlaps. `open` runs from shut (0) to open (1).
export const drawer = (head: HTMLElement, members: HTMLElement[], open: [number, number], duration: number) => {
	const edge = head.offsetTop + head.offsetHeight;
	const last = members.at(-1);
	const height = last ? last.offsetTop + last.offsetHeight - edge : 0;
	const [from, to] = open;
	return members.map((m) => {
		const top = (m.offsetTop - edge) / height;
		const bottom = (m.offsetTop + m.offsetHeight - edge) / height;
		// How much of the row is hidden at each point of opening: all of it until the opening reaches it, none past it.
		const frames: Keyframe[] = (
			[
				[0, 1],
				[top, 1],
				[bottom, 0],
				[1, 0],
			] as const
		)
			.map(([p, hidden]) => ({
				offset: (p - from) / (to - from),
				clipPath: `inset(0 0 ${hidden * m.offsetHeight}px 0)`,
				// Faded in step, so a half-uncovered line of text never shows sharp.
				opacity: 1 - hidden,
			}))
			.sort((a, b) => a.offset - b.offset);
		return m.animate(frames, { id: "drawer", duration, easing: "ease-out", fill: "both" });
	});
};

/** Folds an open stack's conversations back under it, with the rows below following; resolves once they're hidden. */
export async function fold(head: HTMLElement) {
	const list = head.parentElement;
	const id = head.dataset.stack;
	if (!list || !id || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
	const rows = [...list.querySelectorAll<HTMLElement>(":scope > [data-row]")];
	const members = rows.filter((r) => r.dataset.stacked === id);
	const last = members.at(-1);
	if (!last) return;
	const height = last.offsetTop + last.offsetHeight - head.offsetTop - head.offsetHeight;
	const duration = 220;
	// Only rows on screen move; the rest are past the bottom whether they move or not.
	const after = rows.slice(rows.indexOf(last) + 1).filter((r) => r.getBoundingClientRect().top < innerHeight + height);
	// Named like the list's own glides, so the list takes over from where they stop once the stack has closed.
	for (const r of after)
		r.animate(
			{ transform: ["none", `translateY(${-height}px)`] },
			{ id: "glide", duration, easing: "ease-out", fill: "forwards" },
		);
	await Promise.all(drawer(head, members, [1, 0], duration).map((a) => a.finished));
}
