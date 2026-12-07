# Demand 2026-12-07-loan-due-reminder — context

## Who asked

Renato Figueiredo, in the `#demandas` Slack channel, on 2026-12-07.

## Problem

Members currently discover a due date only by looking at their loans. The library wants a
proactive reminder so copies come back on time and renewals happen before the deadline.

## Decisions taken in the conversation

- Reminder is triggered two calendar days before the due date.
- When that trigger day is a non-business day, the reminder moves to the **preceding**
  business day.
- Non-business day means **weekend only** (Saturday and Sunday). Public holidays are not
  considered, and there is no holiday calendar in scope.
- Reminders go out at **09:00 library local time**.
- **One e-mail per member per due date**, listing every title due on that date and the due
  date itself. Loans with different due dates produce different e-mails.
- The e-mail is a pure reminder: it lists the items and the due date and states the renewal
  process. It does **not** carry additional instructions — the member already has all the
  information needed.
- Sender is a **no-reply** address; replies are not read.
- Before sending, the **current status of the loan is checked**: a returned loan is
  suppressed; a renewed loan is suppressed for the old due date and re-scheduled for the
  new one, even when the renewal happens after a reminder was already sent.
- A renewal pushes the due date 14 days forward (rule 2). The reminder always follows the
  current due date, including after a renewal.
- **Suspended members still receive** reminders (they can hold open loans).
- A member with another overdue loan still receives the reminder for the loan that is due.
- A member without an e-mail address is silently ignored — no retry, no log, no alert.

## Out of scope

- Reminders after the due date (overdue notices) — only the two-days-before reminder.
- Reminder for reservations/waiting lists.
- Member opt-out or notification preferences — **out of scope for now, to be revisited**.
- Delivery-failure handling (bounces, retries, librarian alerts).
- E-mail template, layout and subject line — left to UX.
- Time zone handling beyond "library local time".

## Open points / wishes

- None. Everything above was answered by the Requester.

## Classification

**COMPLEX** — it introduces a business flow that does not exist in `rules/business/`
(notification), touches personal data (member e-mail, rule 6) and has 14 scenarios.
HOLD opened for role `business` in issue #5.

## Hold outcome

Issue #5 closed as **APPROVED** by RenatoTadeuFigueiredo on 2026-12-07, as specified:
renewal semantics confirmed, silent skip for members without e-mail confirmed acceptable,
opt-out deferred and recorded as out of scope. No adjustments.
