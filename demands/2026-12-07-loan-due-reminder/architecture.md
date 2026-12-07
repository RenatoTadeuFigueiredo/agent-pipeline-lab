# Architecture — demand 2026-12-07-loan-due-reminder

Stage: architecture · Classification: **COMPLEX** (see `hold-architecture.md`)
Spec: `spec.feature` · Context: `context.md` · UX: `ux.md` (copy signed off in hold #6)

**Hold #7: APPROVED** by RenatoTadeuFigueiredo on 2026-12-07, no comments, no adjustments.
The design below stands as proposed and the five assumptions of section 12 are confirmed with
it. Status: READY FOR DEVELOPMENT.

## 1. Scope

One new **outbound** flow: at 09:00 library local time, two calendar days before a due date
(moved to the preceding business day when that lands on a Saturday or Sunday), send one
e-mail per member per due date listing every title due that date.

Nothing new is exposed to a client. There is no screen, no navigation change and no librarian
interaction, so `library-web` is untouched. The whole feature lives inside `library-api`, plus
one new PostgreSQL table.

The 09:00 status check, the weekend shift and the duplicate guard are the load-bearing parts.
Everything below exists to make those three properties testable and to make a duplicate
impossible rather than unlikely.

### Scenario count

`spec.feature` holds **13** scenarios, not the 14 the PO and UX batons mention. All 13 are
mapped in section 9. The spec is complete; only the count in the baton text is wrong. No
HOLD is needed for it.

## 2. Impact

### Backend — `library-api` (Java 25, Spring Boot)

New package `library.reminder`, wired into the existing `LoanService` lifecycle.

| Component | Kind | What changes |
|---|---|---|
| `reminder.ReminderSchedule` | new, pure | The shift algorithm of section 4, in one place. No Spring, no I/O. |
| `reminder.ReminderSchedulingService` | new, service | Creates, supersedes and suppresses reminder rows. Called transactionally from `LoanService`. |
| `reminder.ReminderDispatchJob` | new, `@Scheduled` | 09:00 daily, zone from `library.time-zone`; also a catch-up run on `ApplicationReadyEvent`. |
| `reminder.ReminderDispatchService` | new, service | Claims due rows, groups by member and due date, renders, sends, records the outcome. |
| `reminder.ReminderRenderer` | new, service | Binds the signed-off copy from `ux.md` §4 to the templates. Singular/plural, `Locale.UK` dates, alphabetical order. |
| `reminder.MailGateway` / `SmtpMailGateway` | new, port + adapter | `MimeMessageHelper`, `multipart/alternative` (HTML + text). The only SMTP-aware class. |
| `reminder.ReminderRepository` | new, repository | Claim query (`FOR UPDATE SKIP LOCKED`), grouping read, guard updates. |
| `loan.LoanService` | changed, service | Three hooks: on create, on renewal (supersede + re-schedule), on return (suppress). |
| `resources/templates/reminder.html` / `.txt` | new | The copy of `ux.md` §4, verbatim. |
| `resources/db/migration/V<n>__loan_reminder.sql` | new | Table, constraints, indexes, backfill (section 3). |

Layering follows rule 1: the job only schedules, `ReminderDispatchService` holds the rules,
the repository only queries. No controller is added or changed.

### Frontend — `library-web`

No change. React 19 and the Design System are not involved: `ux.md` §1 states no screen and
no navigation change, and the only surface is the e-mail. No `frontend` task exists.

### Data — PostgreSQL

One new table `loan_reminder` (section 3) and one backfill for loans open at deploy time.
**Redis is not used**: reminders must survive a cache flush, so they are never `@Cacheable`
(rule 5, second half).

## 3. Data model

```sql
CREATE TABLE loan_reminder (
    id            uuid        PRIMARY KEY,
    loan_id       uuid        NOT NULL REFERENCES loan (id),
    member_id     uuid        NOT NULL REFERENCES member (id),
    due_date      date        NOT NULL,
    scheduled_at  timestamptz NOT NULL,
    status        text        NOT NULL,
    locked_at     timestamptz,
    sent_at       timestamptz,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_at    timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT loan_reminder_status_ck CHECK (status IN (
        'PENDING', 'SENDING', 'SENT',
        'SUPPRESSED_RETURNED', 'SUPERSEDED_RENEWED',
        'SKIPPED_NO_EMAIL', 'EXPIRED_DUE_PASSED')),
    CONSTRAINT loan_reminder_loan_due_uk UNIQUE (loan_id, due_date)
);

CREATE INDEX loan_reminder_due_ix    ON loan_reminder (status, scheduled_at);
CREATE INDEX loan_reminder_member_ix ON loan_reminder (member_id, due_date, status);
```

- `UNIQUE (loan_id, due_date)` is the duplicate guard of scenario 13, enforced by the
  database rather than by application logic. A renewal changes `due_date`, so the renewed
  loan gets a new row while the old one stays as history.
- `member_id` is denormalised on purpose: the dispatch groups by member without joining
  `loan`, and the row keeps its meaning if the loan is later closed.
- `due_date` is copied, not read from `loan` at send time. A reminder belongs to the due
  date it announces; if both diverged, scenario 9 (renew after 09:00) would have no stable
  key.
- Rows are never deleted, so the table doubles as the audit trail the business asked for
  implicitly by requiring exactly one send.

### Migration on existing data

Existing open loans get a row each, with the shift of section 4 computed in SQL:

```sql
INSERT INTO loan_reminder (id, loan_id, member_id, due_date, scheduled_at, status)
SELECT gen_random_uuid(), l.id, l.member_id, l.due_date,
       (CASE
          WHEN EXTRACT(DOW FROM l.due_date - 2) = 0 THEN l.due_date - 4  -- Sunday  -> Friday
          WHEN EXTRACT(DOW FROM l.due_date - 2) = 6 THEN l.due_date - 3  -- Saturday -> Thursday
          ELSE l.due_date - 2
        END) + TIME '09:00',
       'PENDING'
FROM loan l
WHERE l.returned_at IS NULL
  AND l.due_date >= CURRENT_DATE;
```

Loans whose due date has already passed are skipped: overdue notices are out of scope, and a
reminder for a passed due date would contradict that.

**Rollback plan (rule 3).** The migration is purely additive — no existing column is altered
— so the down migration is `DROP TABLE loan_reminder;`. Business data is untouched; the only
loss is the reminder history accumulated since deploy. Verified by running up, down and up
again on a copy before merge.

### Shared definition

The shift exists twice: in the backfill SQL above and in `ReminderSchedule`. The migration
cannot call Java, so a test fixes both to a 14-day fixture and fails if they disagree. This
is deliberate and must not be "simplified" into one copy.

## 4. Trigger algorithm

Canonical, in `ReminderSchedule`:

```
triggerDate(due)  = due - 2 days
                    while triggerDate is Saturday or Sunday: triggerDate -= 1 day
scheduledAt(due)  = triggerDate(due) at 09:00 in library.time-zone
```

Worked against the spec:

| Due date | Minus 2 | Shifted to | Scenario |
|---|---|---|---|
| Wed 2026-01-07 | Mon 2026-01-05 | Mon 2026-01-05 | 1 |
| Mon 2026-01-12 | Sat 2026-01-10 | **Fri 2026-01-09** | 2 |
| Sun 2026-01-11 | Fri 2026-01-09 | Fri 2026-01-09 | 3 |
| Sat 2026-01-10 | Thu 2026-01-08 | **Thu 2026-01-08** | 4 |
| Wed 2026-01-21 (after renewal) | Mon 2026-01-19 | Mon 2026-01-19 | 9 |

`library.time-zone` is a single configured zone (one library, one local time). A DST jump
resolves by `ZonedDateTime` rules; 09:00 is never inside a gap in the target zones.

## 5. Dispatch

1. Cron fires at 09:00 `library.time-zone`; the startup catch-up runs the same method with
   the same guard.
2. Claim:
   ```sql
   SELECT ... FROM loan_reminder
   WHERE status = 'PENDING' AND scheduled_at <= now() AND due_date >= CURRENT_DATE
   ORDER BY member_id, due_date
   FOR UPDATE SKIP LOCKED
   ```
   `SKIP LOCKED` makes several instances safe without a leader election.
3. Per claimed row, re-read the loan and decide before rendering (scenario 7, 8):
   - `returned_at IS NOT NULL` → `SUPPRESSED_RETURNED`, drop.
   - `loan.due_date <> reminder.due_date` (renewed since scheduling) → `SUPERSEDED_RENEWED`,
     drop. The renewal hook already created the row for the new date.
   - `due_date < CURRENT_DATE` → `EXPIRED_DUE_PASSED`, drop.
   - member has no e-mail → `SKIPPED_NO_EMAIL`, drop, no exception (scenario 12).
4. Group the survivors by `(member_id, due_date)` — one message per group, titles sorted
   alphabetically and case-insensitively (scenario 5).
5. Render and hand to `MailGateway`; set `SENT` + `sent_at` only after the SMTP call returns.

### Idempotency

Three independent guards, in order: the `PENDING` filter, the unique constraint, and the
status transition. Re-running the job on the same day sends nothing (scenario 13).

Residual window: a crash between SMTP acceptance and the `SENT` commit re-sends on the next
run. Closing it would need an outbox and a message broker, which is not justified for one
e-mail; the business already accepted "no delivery guarantees". Rows left in `SENDING` with
`locked_at` older than 30 minutes are reset to `PENDING` at the start of a run.

### Failure policy

A transport failure leaves the row `PENDING`, and the next run retries it while the due date
has not passed. A bounce after SMTP acceptance is invisible and not retried — as agreed.
Nothing is shown to librarians and nothing is alerted.

### Logging (rule 5)

INFO per dispatch: `reminderId`, `loanId`, `memberId`, `dueDate`, `outcome`. **No e-mail
address** in any log line; the address appears only in the `MimeMessage`. A test captures the
log appender and asserts the address is absent.

## 6. E-mail contract

- **From**: `Community Library <no-reply@communitylibrary.example>` (config
  `library.reminder.from-address`; the domain is a placeholder until the real one exists).
  **No `Reply-To`**: replies fall back to the no-reply From, which is what the notice says.
- **Subject**: S1 `Reminder: "{title}" is due on {weekday} {d} {Month} {yyyy}`; S2
  `Reminder: {n} titles are due on {weekday} {d} {Month} {yyyy}`. Max 3 titles (rule 1), so
  `{n}` is 2 or 3.
- **Parts**: `multipart/alternative`, HTML first, plain text second.
- **HTML**: `lang="en"`, `<title>` = subject, preheader div, `Community Library` as text,
  one `<h1>`, greeting with `Hello,` fallback, table with two `<th scope="col">` columns,
  `<time datetime="{yyyy-MM-dd}">{weekday} {d} {Month} {yyyy}</time>`, renewal sentence,
  no-reply notice, footer. 16 px, line-height 1.5, system font stack, AA contrast, single
  column, no links.
- **Dates**: `DateTimeFormatter.ofPattern("EEEE d MMMM yyyy", Locale.UK)`. Weekday spelled
  out because a Saturday due date is a closed day.
- **Escaping**: all titles and names through `th:text`, so `<`, `&` and `"` cannot break the
  markup.

The copy in `ux.md` §4 is transcribed, never reworded. If a placeholder is missing there,
it is reported here rather than invented inline.

## 7. API contracts

**No new or changed public endpoint.** The flow is server-initiated; a member cannot pull a
reminder and a librarian has nothing to trigger. Rule 4 therefore has no new surface to
annotate.

Internal contracts the developers must honour:

```java
// LoanService, inside the existing @Transactional methods
void create(...)  -> reminderScheduling.schedule(loan)              // one PENDING row
void renew(...)   -> reminderScheduling.supersedeAndReschedule(loan) // old SUPERSEDED_RENEWED, new PENDING
void giveBack(...)-> reminderScheduling.suppress(loan)               // PENDING -> SUPPRESSED_RETURNED

interface MailGateway { void send(MimeMessage message); }
```

`supersedeAndReschedule` is a no-op when no `PENDING` row exists, which covers scenario 9
(reminder already sent) without a branch in `LoanService`.

Renewal already moves the due date by 14 days (rule 2); the reminder follows it. No change
to the renewal rules themselves.

## 8. Rule compliance

| Rule | Status |
|---|---|
| 1 controller → service → repository | Kept. No controller; rules in `ReminderDispatchService`, queries in the repository. |
| 2 plural nouns under `/api/v1` | Not engaged, no new endpoint. |
| 3 versioned migration + rollback | `V<n>__loan_reminder.sql` + documented down migration. |
| 4 endpoint states its role | Not engaged, no new endpoint. |
| 5 personal data never logged, never in Redis | No address in logs (asserted by test), no Redis use. |
| 6 every scenario has a test | 13/13 mapped in section 9. |
| 7 new dependency needs approval | **Hit** — SMTP relay. This is why the stage is COMPLEX. |

## 9. Test strategy

Unit tests for `ReminderSchedule` and `ReminderRenderer`; `@SpringBootTest` with Testcontainers
PostgreSQL, GreenMail as the SMTP sink (test-scoped) and a fixed `Clock` for everything else.

| # | Scenario | Test |
|---|---|---|
| 1 | Business-day trigger | `ReminderScheduleTest.dueDateWednesday` → Mon 2026-01-05 09:00; IT asserts one message, one row |
| 2 | Monday → Friday | Parameterised `shift`: 2026-01-12 → 2026-01-09 |
| 3 | Sunday → Friday | 2026-01-11 → 2026-01-09 |
| 4 | Saturday → Thursday | 2026-01-10 → 2026-01-08 |
| 5 | Same due date, one e-mail | IT: two loans, one message, two table rows, `2 titles are`, alphabetical |
| 6 | Different due dates | IT: Monday run sends Dune, Tuesday run sends Ulysses, one each |
| 7 | Returned loan | IT: return before the clock, run, no message, `SUPPRESSED_RETURNED` |
| 8 | Renewed before 09:00 | IT: old row `SUPERSEDED_RENEWED`, new row `PENDING` at 2026-01-19 09:00 |
| 9 | Renewed after 09:00 | IT: old row `SENT`, new row `PENDING` at 2026-01-19 09:00 |
| 10 | Suspended member | IT: still one message |
| 11 | Other overdue loan | IT: message lists only Dune |
| 12 | No e-mail address | IT: no message, no exception, `SKIPPED_NO_EMAIL` |
| 13 | Duplicate guard | IT: run twice, second run sends nothing |
| — | Rule 5 | Log capture asserts no address; `ReminderScheduleTest` vs. backfill SQL on the same fixture |
| — | Copy | Snapshot test of the rendered HTML and text against `ux.md` §4 |

## 10. Tasks

- `data` — `V<n>__loan_reminder.sql`: table, check, unique, indexes, open-loan backfill; down migration; up/down/up verified.
- `backend` — `ReminderSchedule` with `triggerDate`/`scheduledAt` and the 14-case unit table.
- `backend` — `ReminderSchedulingService` (`schedule`, `supersedeAndReschedule`, `suppress`) and its three `LoanService` hooks in the same transaction.
- `backend` — `ReminderRepository`: `FOR UPDATE SKIP LOCKED` claim, grouped read, status guards, stale-`SENDING` reset.
- `backend` — `reminder.html` + `reminder.txt`, transcribing `ux.md` §4 exactly.
- `backend` — `ReminderRenderer`: singular/plural, `Locale.UK` date, alphabetical order, escaping, `Hello,` fallback.
- `backend` — `MailGateway` port and `SmtpMailGateway` (`multipart/alternative`, From identity, no `Reply-To`).
- `backend` — `ReminderDispatchJob` (09:00 cron + startup catch-up) and `ReminderDispatchService` with the section 5 decisions.
- `backend` — configuration: `library.time-zone`, `library.reminder.from-address`, `spring.mail.*` from env; secret out of the repository.
- `backend` — logging per section 5 plus the log-capture assertion.
- `backend` — the 13 integration tests of section 9, GreenMail and Testcontainers wiring, fixed `Clock`.

No `frontend` task: `library-web` is untouched.

## 11. Risks

| # | Risk | Handling |
|---|---|---|
| R1 | SMTP relay down at 09:00 | Row stays `PENDING`, retried next run while the due date has not passed. A bounce stays invisible — accepted. |
| R2 | Crash between SMTP accept and commit duplicates a send | Accepted; closing it needs an outbox/broker. Narrowed by `SENT` being written immediately after the call. |
| R3 | Subject over 60 chars with a long title | Not truncated (copy is signed off). Flagged for UX to revisit; body is never truncated. |
| R4 | Application down at 09:00 | Startup catch-up sends on boot if the due date has not passed. |
| R5 | Backfill locks a large `loan` table | Single `INSERT … SELECT`, no rewrite; lab volume is trivial. |
| R6 | Renewal after 09:00 leaves two e-mails in one inbox | Expected by scenario 9; the second one is for the new date. |
| R7 | Address leaks into a log line | Log-capture test; review checklist on the gateway. |
| R8 | Name or title with markup characters | `th:text` escaping, plus a fixture with `<` and `&`. |
| R9 | A loan created after its trigger moment | Sent by the next run while the due date has not passed (section 12, assumption 2). |

## 12. Assumptions to confirm in the hold

1. **SMTP relay** is the delivery channel — a new external dependency (rule 7), configured by
   host, port and credentials from the environment.
2. A loan created *after* its trigger moment (backfill or manual correction) gets its
   reminder at the next run, as long as the due date has not passed, instead of being
   silently dropped.
3. A transport failure is retried until the due date passes; a bounce afterwards is not.
4. The reminder table keeps history; nothing purges it in this scope.
5. `no-reply@communitylibrary.example` is the sender address until a real domain exists.

## 13. Out of scope

Overdue notices, reservation reminders, opt-out and preferences, bounce handling and librarian
alerts, template localisation, any REST endpoint, any screen.
