# HOLD — demand 2026-12-07-loan-due-reminder (stage: architecture)

## Decision needed

May the reminder be built as designed in `architecture.md` — an **outbound SMTP relay** as a
new external dependency, a new **`loan_reminder` table with a backfill of the existing open
loans**, and an **in-process `@Scheduled` dispatch at 09:00** — and are the residual risks
(duplicate on a crash between SMTP accept and commit, missed run while the application is
down, no truncation of long titles) acceptable for a notification the business already
declared guarantee-free?

## Why this is COMPLEX

Three criteria from the Architect role apply, and one is enough:

1. **New external dependency** — the service has no mail transport at all. SMTP host, port,
   credentials and sender domain must be added and operated. Rule 7 makes this an approval.
2. **Personal data** — rule 5: the member's e-mail address is read and used, must never be
   logged and must never reach Redis.
3. **Schema migration on existing data** — the reminder needs its own state table, and loans
   that are already open on deploy day have to be backfilled, which rule 3 subjects to a
   rollback plan.

This is also the first write path in the product that is not initiated by a person.

## What was analysed

- All 13 scenarios in `spec.feature` (`ux.md` and both batons say 14; the file has 13, all
  mapped — the spec is complete, only the count in the baton text is wrong).
- The shift is a pure function of the due date and is defined once in `ReminderSchedule`, with
  the backfill SQL carrying the same expression; a test pins both to one fixture.
- Idempotency rests on `UNIQUE (loan_id, due_date)` in the database, a `PENDING`-only claim
  and a `SENT` transition — three guards, none of them in application memory.
- The 09:00 check re-reads the loan, so a return or a renewal that happened earlier the same
  morning wins over the scheduled row.
- Personal data is confined to rendering; logs carry ids only.
- `library-web` is genuinely untouched: no screen, no endpoint, no navigation change.

## Options considered

1. **Materialised reminder rows + in-process scheduler + SMTP** — proposed. The unique
   constraint makes the duplicate guard structural, the row survives a restart, and the
   renewed-after-09:00 case becomes a re-schedule instead of a special case.
2. **Compute due dates in a nightly query, no table** — smaller migration, but the duplicate
   guard degrades to "the job runs once", and scenario 9 has nowhere to record that the old
   reminder was already sent.
3. **Separate notification service or a broker** — cleaner ownership, clearly too much for
   one e-mail; two new deployables.
4. **E-mail SaaS over HTTPS instead of SMTP** — nicer delivery telemetry later, but adds an
   HTTP client, an API key and a vendor account, and the business explicitly waived delivery
   guarantees, so the telemetry has no consumer yet.

## What has no answer in the rules and should be confirmed

- **Delivery channel** — SMTP relay is assumed. The lab has none configured; the provider and
  credentials are an operations decision, not a design one.
- **Retry shape** — a failed hand-off is retried by the next run while the due date has not
  passed. That is a pragmatic retry, although the approved context says "no retry"; it only
  applies to transport failures, never to bounces.
- **Sender domain** — `no-reply@communitylibrary.example` is a placeholder. SPF/DKIM are out
  of scope here but the real domain has to exist before production.
- **History retention** — nothing purges `loan_reminder` in this scope.
- **Late-created loans** — a loan created after its trigger moment is reminded at the next run
  rather than dropped.

## What to test or check

- Due Monday → Friday, due Sunday → Friday, due Saturday → Thursday; the 09:00 boundary is
  checked by clock injection, not by sleeping.
- Return before 09:00 → no e-mail; renew before 09:00 → old date suppressed, new row for
  +14 days; renew after 09:00 → old e-mail stands, new row for +14 days.
- Run the job twice → one e-mail.
- Member without an e-mail → no e-mail, no stack trace.
- Grep the logs of a send: the address must not appear.
- Up, down, up on a database copy: the down migration must leave business data intact.
- Render a title containing `<` and `&`.

## Decision

Comment the decision here and close the issue: **completed** = approved (comments may ask for
adjustments), **not planned** = rejected.
