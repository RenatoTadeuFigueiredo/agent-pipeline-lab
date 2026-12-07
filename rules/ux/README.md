# UX rules — Community Library Design System

Fictional. These are the only components and patterns that exist.

## Components

`PageHeader`, `DataTable` (sortable, paginated), `FilterBar`, `Button` (primary, secondary,
danger), `TextField`, `Select`, `DatePicker`, `Badge` (neutral, success, warning, danger),
`Modal`, `ConfirmDialog`, `Toast` (success, error), `EmptyState`, `Spinner`.

## Patterns

1. Lists use `PageHeader` + `FilterBar` + `DataTable`. Row actions go in the last column.
2. Create and edit happen in a `Modal` with a form, never on a separate page.
3. Destructive or irreversible actions always go through `ConfirmDialog`.
4. Every list has an `EmptyState`; every async action shows `Spinner` and ends in a `Toast`.
5. Status is always shown with a `Badge`, never with colour alone.
6. Navigation is a fixed sidebar: Books, Members, Loans. Adding an entry is a structural change.

## Accessibility

Every control has a visible label; the whole flow works with the keyboard; contrast AA.
