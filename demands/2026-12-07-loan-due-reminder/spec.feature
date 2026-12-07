Feature: E-mail reminder two days before a loan is due
  A member receives one reminder e-mail per due date, two days before the loan is due,
  so the loan can be returned or renewed in time.

  Background:
    Given the library is open on business days only, Monday to Friday
    And Saturday and Sunday are not business days
    And reminders are sent at 09:00 library local time

  # --- trigger date ---

  Scenario: Reminder when the day two days before the due date is a business day
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    When it is 09:00 on Monday, 2026-01-05
    Then one reminder e-mail is sent to "ana@example.com"
    And the e-mail lists "Dune"
    And the e-mail states the due date 2026-01-07

  Scenario: Reminder for a Monday due date is anticipated to the preceding Friday
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Monday, 2026-01-12
    When it is 09:00 on Friday, 2026-01-09
    Then one reminder e-mail is sent to "ana@example.com"

  Scenario: Reminder for a Sunday due date is sent on the preceding Friday
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Sunday, 2026-01-11
    When it is 09:00 on Friday, 2026-01-09
    Then one reminder e-mail is sent to "ana@example.com"

  Scenario: Reminder for a Saturday due date is sent on Thursday
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Saturday, 2026-01-10
    When it is 09:00 on Thursday, 2026-01-08
    Then one reminder e-mail is sent to "ana@example.com"

  # --- one e-mail per member and due date ---

  Scenario: Several loans due on the same date produce a single e-mail
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    And an open loan of "Ulysses" due on Wednesday, 2026-01-07
    When it is 09:00 on Monday, 2026-01-05
    Then one reminder e-mail is sent to "ana@example.com"
    And the e-mail lists "Dune" and "Ulysses"

  Scenario: Loans due on different dates produce one e-mail per due date
    Given an active member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    And an open loan of "Ulysses" due on Thursday, 2026-01-08
    When it is 09:00 on Monday, 2026-01-05
    Then one reminder e-mail is sent to "ana@example.com" listing "Dune"
    When it is 09:00 on Tuesday, 2026-01-06
    Then one reminder e-mail is sent to "ana@example.com" listing "Ulysses"

  # --- current status is checked before sending ---

  Scenario: Returned loan produces no reminder
    Given an open loan of "Dune" due on Wednesday, 2026-01-07
    And the loan is returned on Monday, 2026-01-05 before 09:00
    When it is 09:00 on Monday, 2026-01-05
    Then no reminder e-mail is sent for this loan

  Scenario: Renewed loan produces no reminder for the old due date
    Given an open loan of "Dune" due on Wednesday, 2026-01-07
    And the loan is renewed on Monday, 2026-01-05 before 09:00
    When it is 09:00 on Monday, 2026-01-05
    Then no reminder e-mail is sent for due date 2026-01-07
    And a reminder for the new due date 2026-01-21 is scheduled

  Scenario: Renewal after the reminder was sent produces a reminder for the new due date
    Given an open loan of "Dune" due on Wednesday, 2026-01-07
    When the reminder for 2026-01-07 is sent at 09:00 on Monday, 2026-01-05
    And the loan is renewed on Monday, 2026-01-05 after 09:00
    Then one reminder e-mail is sent for due date 2026-01-21
    And its trigger date is Wednesday, 2026-01-19

  # --- recipient status ---

  Scenario: Suspended member still receives the reminder
    Given a suspended member with e-mail "ana@example.com"
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    When it is 09:00 on Monday, 2026-01-05
    Then one reminder e-mail is sent to "ana@example.com"

  Scenario: Member with another overdue loan still receives the reminder
    Given an active member with e-mail "ana@example.com"
    And an overdue loan of "Ulysses"
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    When it is 09:00 on Monday, 2026-01-05
    Then one reminder e-mail is sent to "ana@example.com" listing "Dune"

  # --- delivery ---

  Scenario: Member without an e-mail address is ignored
    Given a member without an e-mail address
    And an open loan of "Dune" due on Wednesday, 2026-01-07
    When it is 09:00 on Monday, 2026-01-05
    Then no reminder e-mail is sent
    And no error is raised

  Scenario: Exactly one reminder per loan and due date
    Given an open loan of "Dune" due on Wednesday, 2026-01-07
    When the reminder for 2026-01-07 is sent at 09:00 on Monday, 2026-01-05
    Then no further reminder for 2026-01-07 is sent on the same day or later
