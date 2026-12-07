# UX — demand 2026-12-07-loan-due-reminder

Stage: ux · Classification: **COMPLEX** (see `hold-ux.md`)
Spec: `spec.feature` · Context: `context.md` · Business hold #5: APPROVED, no adjustments

## 1. Scope

One new **surface**: a transactional e-mail to the member.

- **No screen is created** and **navigation is unchanged** (Books, Members, Loans stay as
  they are). The librarian does nothing: reminders are automatic and nothing about a send is
  shown in the UI, not even a failure — a member without an e-mail is skipped silently, and
  bounces/retries are out of scope.
- The e-mail is the whole deliverable. It is therefore a **new pattern** for this Design
  System, which only describes web components. Everything below is the design of that
  pattern; `hold-ux.md` records the parts the specification left open.

## 2. Surfaces and states

Only one e-mail is designed, with a singular and a plural variant. There is no empty screen
and no loading state in the e-mail; the states below are send-time outcomes.

| # | Surface / state | What the member sees | Scenarios covered |
|---|---|---|---|
| S1 | Reminder e-mail, **one title** | Subject, greeting, one-row table, due date, renewal sentence, no-reply notice | 1, 2, 3, 4, 10, 11 |
| S2 | Reminder e-mail, **two or three titles, same due date** | Same, with a 2–3 row table and plural subject | 5, 10, 11 |
| S3 | **Two e-mails, different due dates** | Two independent S1/S2 messages, one per due date, one business day apart | 6 |
| S4 | **Suppressed — loan returned** | No e-mail | 7 |
| S5 | **Suppressed — loan renewed before 09:00** | No e-mail for the old due date; a new S1/S2 is scheduled for the new due date | 8 |
| S6 | **Re-scheduled — loan renewed after 09:00** | The old e-mail stays in the inbox; a new S1/S2 arrives for the new due date | 9 |
| S7 | **Skipped — member without e-mail** | Nothing; no error is shown anywhere | 12 |
| S8 | **Duplicate guard** | Nothing extra; exactly one message per loan and due date | 13 |

Scenario 1 (business-day trigger) and 2–4 (weekend shift) produce the same message: the
shift changes only *when* it is sent, never the copy. Scenario 4 (Saturday due date) is the
one case where the due date falls on a day the library is closed — the weekday is therefore
spelled out in the message so the member can plan around it.

## 3. Components

Named from `rules/ux/README.md`, with what degrades in e-mail:

- **`PageHeader`** — the header block: library name as text, then the `<h1>`. No logo file
  exists in the Design System, so the header is text only (survives images-off clients).
- **`DataTable`** — a static two-column table (`Title`, `Due date`), one row per item,
  `<th scope="col">` headers. In e-mail it cannot sort or paginate; rule 1 caps a member at
  3 open loans, so it never needs to.
- **`Button`** — **not used**. No URL is defined and the requester said it is merely a
  reminder, so there is no call to action (confirmed in hold #6).
- **`Badge`** — **not used**. The `Due soon` badge was dropped in hold #6: the subject line
  already carries the urgency, so the header stays text. Nothing in the message is conveyed
  by colour.
- Not applicable: `FilterBar`, `TextField`, `Select`, `DatePicker`, `Modal`,
  `ConfirmDialog`, `Toast`, `Spinner`, `EmptyState` — all are interactive or in-app, and an
  e-mail has no interaction and no in-app feedback.

## 4. Copy

Language: English, matching the rules and the spec. Placeholders in `{ }`.

**Subject**

- S1: `Reminder: "{title}" is due on {weekday} {d} {Month} {yyyy}`
- S2: `Reminder: {n} titles are due on {weekday} {d} {Month} {yyyy}`

Both stay under 60 characters in the normal case, so mobile clients do not truncate them.

**Preheader:** `Return or renew by {weekday} {d} {Month} {yyyy}.`

**Body (S2; S1 uses the singular sentence and one row)**

```
Community Library

{n} titles are due on {weekday} {d} {Month} {yyyy}

Hello {member name},

The items below are due on {weekday} {d} {Month} {yyyy}.

  Title                     Due date
  {title 1}                 {weekday} {d} {Month} {yyyy}
  {title 2}                 {weekday} {d} {Month} {yyyy}

To renew, ask at the library counter before the due date. A loan can be renewed
once, and only if nobody is waiting for the title.

This message comes from a no-reply address.

Community Library
```

**Plain-text alternative**

```
Community Library

{n} titles are due on {weekday} {d} {Month} {yyyy}

Hello {member name},

The items below are due on {weekday} {d} {Month} {yyyy}.

- {title 1} — due {weekday} {d} {Month} {yyyy}
- {title 2} — due {weekday} {d} {Month} {yyyy}

To renew, ask at the library counter before the due date. A loan can be renewed
once, and only if nobody is waiting for the title.

This message comes from a no-reply address.

Community Library
```

**Copy rules**

- Singular/plural is agreed with the count: `1 title is` / `2 titles are`, `item` /
  `items`.
- The greeting uses the member's registered name. When the member has no name on record the
  greeting falls back to a plain `Hello,` (confirmed in hold #6).
- Titles are listed **alphabetically** so the same set always renders identically; no
  author, because a book has only a title (business rules, Concepts).
- The due date appears in the subject, the preheader, the lead sentence and every row.
- Date format `Wednesday 7 January 2026` (British English, weekday spelled out), with
  `datetime="2026-01-07"` on the `<time>` element.
- No exclamation marks, no marketing, no second call to action, no renewal deadline beyond
  the due date itself.
- The no-reply notice is mandatory: without it members reply into a void.

## 5. Accessibility

- `<html lang="en">`, `<title>` equal to the subject, one `<h1>`, then the table — reading
  order matches the visual order.
- The table has `<th scope="col">` on both columns; the lead sentence names the due date,
  so the table needs no separate caption.
- Body text 16 px, line-height 1.5, system font stack (no web fonts, they are stripped).
- Contrast AA on all body and header text.
- Single column, no fixed widths, no horizontal scroll at 320 px; short column labels keep
  the table readable on narrow screens.
- No links in the message (no CTA, confirmed in hold #6), so nothing depends on link styling.
- Legible at 200 % zoom; nothing conveyed by images, so nothing is lost with images off.
- Subject under 60 characters; preheader repeats the due date for the inbox preview.

## 6. Decisions closed in hold #6

Hold #6 (APPROVED, no other adjustments) settled every open point:

- Renewal is channelled to the **library counter** — no phone number, no URL.
- **No call-to-action** button or link.
- Greeting uses the registered name, falling back to `Hello,`.
- The no-reply notice and the rule 2 renewal condition are **kept**.
- The `Due soon` badge is **dropped**; the subject line carries the urgency.

UX stage complete. Nothing is left open for the Architect beyond how the send is triggered
and rendered.
