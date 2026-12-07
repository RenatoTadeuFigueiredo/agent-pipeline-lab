# HOLD — demand 2026-12-07-loan-due-reminder (stage: spec)

## Decision needed

May the library start sending automated e-mail reminders to members two days before a loan
is due, as specified, and are the choices below the ones the business wants?

## Why this is COMPLEX

- `rules/business/` describes entities and lending rules but **no notification flow** at
  all: delivery, timing, batching and status checks are new business ground.
- It uses **member e-mail**, which rule 6 classifies as personal data.
- It has 14 scenarios, above the 8-scenario threshold.

## What was analysed

The full specification is in `spec.feature`; the requester's decisions are in `context.md`.
In short: reminder two calendar days before the due date, shifted to the preceding business
day when that falls on a weekend, sent at 09:00 local time, one e-mail per member and due
date listing all titles due that day, from a no-reply address, without renewal
instructions. Before sending, the loan status is checked: returned loans are suppressed, and
a renewal suppresses the old reminder and schedules a new one for the new due date.

## Options considered

1. **Calendar-day trigger with weekend shift to the preceding business day** — chosen; it
   gives a stable lead time and never lands on a day the library is closed.
2. Shift to the *following* business day — rejected; a Monday due date would only be
   reminded on the due date itself.
3. Include public holidays — rejected by the requester; weekends alone define non-business
   days.
4. One e-mail per loan instead of per due date — rejected; one message per member per due
   date was chosen deliberately.
5. Remind suspended members — kept, since rule 4 only blocks borrowing.

## What has no answer in the rules and should be confirmed

- **Renewal semantics:** the spec assumes a renewal moves the due date 14 days forward
  (rule 2) and that the reminder follows the new due date, including when the renewal
  happens after a reminder was already sent.
- **No delivery guarantees:** with no e-mail address the member is silently skipped; there
  is no retry, log or librarian alert. Confirm that is acceptable.
- **No opt-out:** members cannot disable the reminder in this scope.

## What to test or check

- Due Monday → sent Friday; due Sunday → sent Friday; due Saturday → sent Thursday.
- Two loans due on the same date → one e-mail naming both titles.
- Return before 09:00 on the reminder day → no e-mail.
- Renew before 09:00 → no e-mail for the old date, a new reminder for the new date.
- Renew after 09:00 on the reminder day → the old e-mail stays sent, a new one is scheduled.
- No duplicate e-mail for the same loan and due date.

## Decision

Comment the decision here and close the issue: **completed** = approved (comments may ask
for adjustments), **not planned** = rejected.
