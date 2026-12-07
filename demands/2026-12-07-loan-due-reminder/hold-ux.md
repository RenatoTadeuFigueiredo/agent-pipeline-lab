# HOLD — demand 2026-12-07-loan-due-reminder (stage: ux)

## Decision needed

May the reminder e-mail be built exactly as designed in `ux.md` — in particular, does the
renewal sentence name the **library counter** as the channel, and is it correct that the
message carries **no call-to-action button or link**?

## Why this is COMPLEX

Two criteria from the UX role apply:

1. **A pattern that is not in `rules/ux/`.** The Design System only describes web
   components (`DataTable`, `Modal`, `Toast`…). A transactional e-mail — subject line,
   preheader, plain-text alternative, no interaction, no in-app feedback — is a new pattern.
   `ux.md` maps it onto the existing components where it can and records where it cannot.
2. **The specification leaves user-facing behaviour undefined.** The conversation settled
   *what* is sent and *when*, but never *what the words are*. Subject line, greeting, date
   format, ordering, renewal wording and the no-reply notice were all assumed by UX.

No screen and no navigation change are involved, so those criteria do not apply.

## What was analysed

All 13 scenarios in `spec.feature` are mapped to one of eight surfaces/states in `ux.md`
section 2. The weekend shift (scenarios 2–4) changes only the send day, never the copy;
scenarios 7–13 are suppressions, skips and the duplicate guard, and produce no new content.
Because rule 1 caps a member at 3 open loans, the item list never needs truncation.

Two facts shaped the copy:

- Replies go to a no-reply address, so the e-mail must **say so** — otherwise members
  reply and never learn it went nowhere.
- A Saturday due date is a day the library is closed, so the weekday is spelled out in the
  date to let the member plan around it.

## Options considered

1. **No call to action, renewal sentence naming the counter** — proposed. Matches "it is
   merely a reminder; the member already has all the information" and needs no URL.
2. No call to action, **no** renewal sentence — rejected: the requester explicitly asked
   the message to state the renewal process.
3. A **primary `Button`** linking to the member area — plausible, but no URL exists and rule
   5 says members can only see their own loans, so the destination would have to be
   invented.
4. **"Reply to this e-mail to renew"** — rejected: the sender is no-reply.

## What has no answer in the rules and was assumed

- **Renewal channel** — `ux.md` says "ask at the library counter". Rule 5 says only
  librarians register loans and returns, which supports the counter, but the library may
  prefer phone or an online member area.
- **Sender display name** — "Community Library" over the no-reply address; the address
  itself is defined by the Architect.
- **Greeting** — the member's registered name ("Hello Ana,"). If names are unreliable, the
  fallback is a plain "Hello,".
- **Language** — English, like the rules and the spec.
- **Renewal condition** — the e-mail repeats rule 2 ("once, and only if nobody is waiting").
  It is the member's only warning that a renewal may be refused.
- **Scenario count** — the baton says 14 scenarios; `spec.feature` has 13. UX mapped all
  13 and did not touch the spec.

## What to test or check

- Read the S2 body in `ux.md` section 4 aloud: does it say enough without saying too much?
- Is "ask at the library counter" the right channel, or should it name a phone number or a
  URL? If a URL, should it be a `Button`?
- Is "Due soon" in the header useful, or noise on a one-line reminder?
- Does the no-reply notice read politely enough?
- Singular and plural subjects both under 60 characters — check they are not truncated in
  the library's usual mail client.

## Decision

Comment the decision here and close the issue: **completed** = approved (comments may ask
for adjustments), **not planned** = rejected.
