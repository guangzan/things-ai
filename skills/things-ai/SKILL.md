---
name: things-ai
description: Operate Things 3 through the local `ta` CLI or MCP server with verified writes, safe id resolution, and explicit handling of Things limitations.
---

# Things AI

Use this skill when the user asks to inspect, search, create, edit, complete,
reopen, delete, tag, organize into areas, regroup a project with headings, empty
the Trash, or import Things 3 items.

## Preconditions

1. Run `ta doctor --json`.
2. Require `database_readable: true`.
3. For writes, require `things_app_installed: true` and `token_configured: true`
   when the operation uses `things:///update`.
4. If permission is denied, ask the user to grant Full Disk Access; do not try
   to bypass macOS permissions.

## Operating rules

- Prefer `ta mcp` when the client supports MCP; otherwise use the CLI.
- Use `--json` for every machine-read call.
- Start with a small `--limit`.
- Listings carry at most 200 characters of notes and set `notes_truncated`;
  pass `--notes` for full text in a list, or use `ta show <id>` for one item.
- Resolve by stable id returned from `list`, `search`, or `get`.
- Never guess when an operation returns `ambiguous`; choose a returned id or ask.
- Use `--dry-run` before a complex or bulk write.
- Read `verification.verified` after every write.
- If verification is false, read the item again before retrying.
- Never write the Things SQLite database directly.

## Recommended workflow

```sh
ta doctor --json
ta today --json --limit 20
ta search "term" --json --limit 10
ta show <id> --json
ta edit <id> --deadline 2026-10-24 --dry-run --json
ta edit <id> --deadline 2026-10-24 --json
ta edit <id> --reminder 09:30 --dry-run --json
ta edit <id> --reminder 09:30 --json
ta area --json
ta trash --json --limit 20
```

## Limitations to state explicitly

- Reminders can be set or replaced through `--reminder HH:MM`; creates default
  to today, while edits preserve the existing scheduled date.
- Reminder times must be strict 24-hour `HH:MM`. `anytime`, `someday`, and
  unscheduled items cannot carry a reminder.
- Clearing only a reminder is unsupported; use the Things app so the schedule
  is not changed accidentally.
- Repeating items reject `when`, `reminder`, `deadline`, and status changes.
- Repeating templates stay out of ordinary lists, including bare
  `--not-trashed` listings; use `ta repeating` and address templates by
  full id. When an instance and template share a title, title lookups choose
  the instance.
- Recurrence rules are edited in Things; use `ta repeat <id>`.
- The URL scheme cannot move an existing item to Inbox.
- Delete moves to Things Trash and requires confirmation; `empty-trash` is
  permanent and also requires `--yes`.
- An item that is already in the Trash cannot be deleted again; only
  `empty-trash` removes it.
- Areas can be created, renamed, and deleted; deleting an area keeps its
  projects and to-dos.
- Headings cannot be created in an existing project. Use
  `ta project regroup` to rebuild the project, or edit headings in Things.
- Items in Things Trash are reachable by id but are never matched by title.
- Unknown tags are ignored unless `--create-tags` is set.

## Bulk status

`done`, `cancel`, and `reopen` accept filters instead of a target:

```sh
ta done --project "Launch" --deadline-to 2026-12-31 --dry-run --json
ta done --project "Launch" --deadline-to 2026-12-31 --yes --json
ta reopen --tag follow-up --yes --json
```

At least one scoping filter is required. The status filter is derived from the
command, so do not pass `--status`. `--yes` is required unless `--dry-run` is
set. Read `matched`, `requested`, `skipped`, and `verification.verified`.
Repeating to-dos appear in `skipped` with reason `repeating`; already-closed
items do not match a second run. Batches above 500 to-dos are rejected, and
`--limit` / `--offset` are rejected rather than silently ignored.

## Regroup a project

```sh
ta project regroup "Launch" --by deadline --dry-run --json
ta project regroup "Launch" --by deadline \
  --heading-format "%Y年%-m月%-d日" --undated-heading "未排期" --yes --json
```

`--by` is `deadline`, `start-date`, or `created-at`. The command creates a
replacement project with headings, moves every non-repeating to-do (preserving
ids and fields), verifies each move, and then trashes the original unless
`--keep-old` is set. Closed projects must be reopened first. Inspect
`verification.verified`, `moved`, and `old_trashed`; if verification fails the
original is kept.

## Bulk import

Validate the JSON array first:

```sh
ta import payload.json --dry-run --json
ta import payload.json --json
```

Read both returned arrays. Each top-level or nested to-do/project create is in
`created` with a `path`, `type`, `title`, `confirmed`, and, when confirmed, an
`id`. Each `operation: update` is in `updated` with its `id`, requested and
observed status, and a reason such as `target-not-found`,
`status-not-applied`, `fields-not-verified`, or `not-verified`. Same-title
creates are paired in creation order. A mixed update can report
`fields-not-verified` even after its status landed; only status-only updates
can be fully confirmed. Checklist-item updates accept only completed/canceled
and are read back from `TMChecklistItem`. Update destinations are preflighted
as references, so a valid move to another project/area is allowed. To-dos use
`list`/`list-id` and `heading`/`heading-id`; projects use `area`/`area-id`.
Ids must exist and match the item type; empty ids and fields for the wrong item
type are `conflict` errors. Nested updates must belong to their parent. If an item is
`not-found` or `ambiguous`, or the import used `--no-verify`, search for the
title before retrying; never claim full field verification. Headings are not
part of `created`.
