// SPDX-License-Identifier: Apache-2.0

import { type ReactNode, useLayoutEffect, useRef, useState } from "react";
import { Archive, Clock, Paperclip, Star, StarFilled, Trash2 } from "../../icons";
import { cn } from "../../lib";
import { formatMailDate, formatMailDateLong } from "../../mail-date";
import { Checkbox } from "../checkbox";
import { Tooltip } from "../tooltip";
import { LabelChip, type LabelColor, type MailLabel } from "./label";
import { SenderCard } from "./sender-card";
import { SnoozePicker } from "./snooze-picker";
import { fold } from "./stack";

export type MessageRowProps = {
	from: string;
	/** The sender's address; with it, hovering the name shows a card about the sender. */
	email?: string;
	subject: string;
	snippet?: string;
	/** Shown as chips in front of the subject, at most two. */
	labels?: MailLabel[];
	/** The account it came to, where several are mixed: its name is read out, its color tints the sender. */
	account?: { name: string; color?: LabelColor | null };
	date: Date;
	unread?: boolean;
	/** Just came in: the list marks it with a short glow. */
	fresh?: boolean;
	selected?: boolean;
	/** Some row in the list is selected: checkboxes stay visible on every row. */
	selecting?: boolean;
	attachments?: number;
	/** Messages in the conversation this row stands for, shown after the sender from two on. */
	count?: number;
	starred?: boolean;
	onStar?: () => void;
	onOpen?: () => void;
	/** The pointer or focus arrived, so the row is likely opened next: a chance to load what it shows. */
	onPreload?: () => void;
	onArchive?: () => void;
	onSnooze?: (until: Date) => void;
	onDelete?: () => void;
	/** Shown on the sender card. */
	onWrite?: () => void;
	onShowMessages?: () => void;
	/**
	 * The row heads a stack of conversations from one sender: it looks like a deck, opening it unfolds them below and
	 * its actions apply to all of them. `count` is how many conversations it holds.
	 */
	stack?: { id: string; open: boolean; onToggle: () => void };
	/** The id of the open stack this row belongs to, so it unfolds from under it. */
	stacked?: string;
};

const action =
	"grid size-7 place-items-center rounded-md text-muted outline-none hover:bg-hover hover:text-ink active:scale-95 focus-visible:outline-2 [&_svg]:size-4";

/**
 * One message in a list. Hovering (or focusing) swaps the date for quick actions; on touch, swiping left archives
 * and swiping right opens snooze. Shortcuts while focused: Enter open, E archive, H snooze, # delete. Selecting
 * is handled by MessageList.
 */
export function MessageRow({
	from,
	email,
	subject,
	snippet,
	labels = [],
	account,
	date,
	unread = false,
	fresh,
	selected = false,
	selecting = false,
	attachments = 0,
	count = 1,
	starred = false,
	onStar,
	onOpen,
	onPreload,
	onArchive,
	onSnooze,
	onDelete,
	onWrite,
	onShowMessages,
	stack,
	stacked,
}: MessageRowProps) {
	const [snoozing, setSnoozing] = useState(false);
	const [dx, setDx] = useState(0);
	const swipe = useRef<{ x: number; y: number; axis?: "x" | "y" } | null>(null);
	const content = useRef<HTMLDivElement>(null);
	// The content follows the finger; set directly instead of through a style prop.
	useLayoutEffect(() => {
		if (content.current) content.current.style.transform = dx ? `translateX(${dx}px)` : "";
	}, [dx]);

	// Touch only: a mouse drag over rows is selection, not a swipe.
	const release = () => {
		const el = content.current;
		const width = el?.offsetWidth ?? 1;
		swipe.current = null;
		if (Math.abs(dx) < width * 0.35 || !el) {
			el?.animate(
				{ transform: [`translateX(${dx}px)`, "none"] },
				{ duration: 200, easing: "cubic-bezier(0.2, 0.8, 0.2, 1)" },
			);
			setDx(0);
			return;
		}
		const out = dx < 0 ? -width : width;
		el.animate(
			{ transform: [`translateX(${dx}px)`, `translateX(${out}px)`] },
			{ duration: 160, easing: "ease-in", fill: "forwards" },
		).finished.then(() => {
			if (dx < 0) onArchive?.();
			else {
				for (const a of el.getAnimations()) a.cancel();
				setDx(0);
				setSnoozing(true);
			}
		});
	};

	// Actions the app doesn't handle aren't offered.
	const icon = (label: string, shortcut: string, children: ReactNode, onClick?: () => void) =>
		onClick && (
			<Tooltip content={label} shortcut={shortcut}>
				<button
					type="button"
					aria-label={label}
					className={action}
					onClick={(e) => {
						e.stopPropagation();
						onClick();
					}}
				>
					{children}
				</button>
			</Tooltip>
		);

	// A stack folds its conversations back under itself before they leave the list.
	const row = useRef<HTMLDivElement>(null);
	// The stack takes its closed look while they fold, not after.
	const [closing, setClosing] = useState(false);
	const open = !!stack?.open && !closing;
	const toggle = () => {
		if (!stack) return onOpen?.();
		if (!stack.open || !row.current) return stack.onToggle();
		setClosing(true);
		void fold(row.current).then(() => {
			stack.onToggle();
			setClosing(false);
		});
	};

	return (
		<div
			ref={row}
			data-row
			data-fresh={fresh || undefined}
			data-stack={stack?.id}
			data-stacked={stacked}
			role="option"
			tabIndex={0}
			aria-selected={selected}
			aria-label={`${unread ? "Unread, " : ""}${from}${stack ? `, ${stack.open ? "open " : ""}stack of ${count} conversations` : count > 1 ? `, ${count} messages` : ""}${account ? `, to ${account.name}` : ""}, ${subject}, ${formatMailDateLong(date)}`}
			// A hairline between rows, starting at the sender so the checkbox column stays open. A stack has its deck
			// instead, in the room below it.
			className={cn(
				"group relative touch-pan-y overflow-hidden rounded-md outline-none select-none focus-visible:outline-2 focus-visible:-outline-offset-2",
				stack
					? "pb-2"
					: "after:absolute after:right-4 after:bottom-0 after:left-15 after:h-px after:bg-line last:after:hidden",
			)}
			onClick={toggle}
			onPointerEnter={onPreload}
			onFocus={onPreload}
			onKeyDown={(e) => {
				if (e.target !== e.currentTarget) return;
				const key = e.key.toLowerCase();
				if (key === "enter") toggle();
				else if (key === "e") onArchive?.();
				else if (key === "h" && onSnooze) setSnoozing(true);
				else if (key === "s") onStar?.();
				else if (key === "#") onDelete?.();
				else return;
				e.preventDefault();
			}}
			onPointerDown={(e) => {
				if (e.pointerType === "touch") swipe.current = { x: e.clientX, y: e.clientY };
			}}
			onPointerMove={(e) => {
				const s = swipe.current;
				if (!s) return;
				const mx = e.clientX - s.x;
				const my = e.clientY - s.y;
				s.axis ??= Math.abs(mx) > 8 ? "x" : Math.abs(my) > 8 ? "y" : undefined;
				if (s.axis === "y") swipe.current = null;
				else if (s.axis === "x") setDx(mx);
			}}
			onPointerUp={() => swipe.current?.axis === "x" && release()}
			onPointerCancel={() => {
				swipe.current = null;
				setDx(0);
			}}
		>
			{/* What a swipe reveals: archive on the right (swiping left), snooze on the left (swiping right). */}
			{dx !== 0 && (
				<div
					className={cn(
						"absolute inset-x-0 top-0 flex h-11 items-center rounded-md px-4 text-on-ink [&_svg]:size-4",
						dx < 0 ? "justify-end bg-positive" : "bg-accent",
					)}
				>
					{dx < 0 ? <Archive strokeWidth={1.75} /> : <Clock strokeWidth={1.75} />}
				</div>
			)}
			{/* The conversations under a closed stack peek out below it, each a little narrower, like a deck. */}
			{stack && (
				<span aria-hidden>
					{/* The card in front, a little in from the edges and below the row above, so its frame never meets a hairline or the panel's edge; the text stays in line with other rows. */}
					<span
						className={cn(
							"absolute inset-x-1 top-1 h-10 rounded-md border transition-colors duration-150",
							open ? "border-transparent" : "border-line",
						)}
					/>
					{["inset-x-2.5 top-11", "inset-x-4 top-12"].map((at) => (
						<span
							key={at}
							className={cn(
								"absolute h-1 origin-top rounded-b-md border border-t-0 border-line bg-sunken transition duration-150 ease-out",
								at,
								open && "scale-y-0 opacity-0",
							)}
						/>
					))}
				</span>
			)}
			<div ref={content} className={cn("relative flex h-11 items-center gap-3 pr-4 pl-2", dx !== 0 && "bg-paper")}>
				{/* The whole left edge, not just the checkbox: press to toggle, drag across rows to select them (MessageList). */}
				<span data-select-handle className="absolute inset-y-0 left-0 z-10 w-12 touch-none" />
				<span
					className={cn(
						"flex opacity-0 transition-opacity duration-150 group-hover:opacity-100 group-focus-visible:opacity-100",
						(selecting || selected) && "opacity-100",
					)}
				>
					<Checkbox aria-hidden tabIndex={-1} checked={selected} className="pointer-events-none" />
				</span>
				<span aria-hidden className={cn("size-1.5 shrink-0 rounded-full bg-accent", !unread && "invisible")} />
				<span className={cn("flex w-40 shrink-0 items-baseline gap-1.5", unread ? "font-semibold" : "text-muted")}>
					<span
						data-label-color={account?.color ?? undefined}
						className={cn("truncate", account?.color && "label-text")}
					>
						{email ? (
							<SenderCard name={from} email={email} onWrite={onWrite} onShowMessages={onShowMessages}>
								{from}
							</SenderCard>
						) : (
							from
						)}
					</span>
					{count > 1 && <span className="shrink-0 text-xs font-normal text-muted">{count}</span>}
				</span>
				{/* An open stack lists its conversations right below, so it keeps only the sender. */}
				<span
					className={cn(
						"flex min-w-0 flex-1 items-center gap-1.5",
						stack && "transition-opacity duration-150",
						open && "opacity-0",
					)}
				>
					{labels.slice(0, 2).map((l) => (
						<LabelChip key={l.name} {...l} />
					))}
					<span className="min-w-0 truncate">
						<span className={unread ? "font-semibold" : "text-muted"}>{subject}</span>
						{snippet && <span className="text-muted"> · {snippet}</span>}
					</span>
				</span>
				{starred && <StarFilled aria-label="Starred" className="size-4 shrink-0 text-muted" />}
				{attachments > 0 && (
					<Paperclip
						aria-label={`${attachments} attachments`}
						strokeWidth={1.75}
						className="size-4 shrink-0 text-muted"
					/>
				)}
				{/* Date and actions share one slot and crossfade, so nothing around them moves. */}
				<span className="relative grid min-w-24 shrink-0 justify-items-end">
					<span
						className={cn(
							"col-start-1 row-start-1 self-center text-sm text-muted transition-opacity duration-150 group-hover:opacity-0 group-focus-visible:opacity-0",
							snoozing && "opacity-0",
							unread && "font-medium text-ink",
						)}
					>
						{formatMailDate(date)}
					</span>
					<span
						className={cn(
							"pointer-events-none col-start-1 row-start-1 flex opacity-0 transition-opacity duration-150 group-hover:pointer-events-auto group-hover:opacity-100 group-focus-visible:pointer-events-auto group-focus-visible:opacity-100",
							snoozing && "pointer-events-auto opacity-100",
						)}
					>
						{icon(starred ? "Unstar" : "Star", "S", starred ? <StarFilled /> : <Star strokeWidth={1.75} />, onStar)}
						{icon("Archive", "E", <Archive strokeWidth={1.75} />, onArchive)}
						{onSnooze && (
							<SnoozePicker
								open={snoozing}
								onOpenChange={setSnoozing}
								onSnooze={onSnooze}
								trigger={
									<button
										type="button"
										aria-label="Snooze"
										title="Snooze (H)"
										className={action}
										onClick={(e) => {
											e.stopPropagation();
											setSnoozing(true);
										}}
									>
										<Clock strokeWidth={1.75} />
									</button>
								}
							/>
						)}
						{icon("Delete", "#", <Trash2 strokeWidth={1.75} />, onDelete)}
					</span>
				</span>
			</div>
		</div>
	);
}
