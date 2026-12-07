# Business rules — Community Library

Fictional product used to exercise the pipeline.

## Concepts

- **Member**: a person registered at the library. Has a name, an e-mail and a status
  (active or suspended).
- **Book**: a title. A title has one or more **copies**.
- **Loan**: one copy lent to one member, with a loan date and a due date.
- **Librarian**: staff user. Registers members, books and loans.

## Rules

1. A member can have at most **3 open loans**.
2. A loan lasts **14 days**. It can be renewed **once**, for 14 more days, if nobody is
   waiting for the title.
3. A member with an **overdue loan** cannot borrow or renew until it is returned.
4. A suspended member cannot borrow.
5. Only librarians register loans and returns. Members can only see their own loans.
6. Member e-mail is personal data: it is shown only to librarians and to the member.

Anything not written here is undefined and must be asked.
