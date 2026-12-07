# Architecture rules — Community Library

Fictional.

## Stack

- **Backend**: Java 25, Spring Boot. One service, `library-api`, REST over JSON.
- **Frontend**: React 19, TypeScript. One single-page app, `library-web`.
- **Data**: PostgreSQL is the system of record. Redis is cache only, never the source of truth.

## Rules

1. Layers in the backend: controller → service → repository. Business rules live in services.
2. REST resources are plural nouns under `/api/v1`. Breaking changes need a new version.
3. Schema changes go through versioned migrations. A migration on existing data needs a
   rollback plan.
4. Every endpoint states which role may call it (librarian or member).
5. Personal data (member e-mail) is never logged and never cached in Redis.
6. Every Gherkin scenario maps to at least one automated test.
7. New services, datastores or external dependencies need approval from the architecture owner.
