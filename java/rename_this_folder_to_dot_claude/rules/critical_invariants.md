---
paths:
  - "**/*.java"
---

# Critical Invariants

These are the defects behind the most expensive production incidents. Each of them passes a casual review. When code touches money, external writes, persistence or access control, these invariants win over convenience and over any other example in `rules/` or `standards/`.

## 1. Retry only what is safe to repeat

- Retry GET/PUT/DELETE, or a POST/PATCH that carries an idempotency key the other side honours. A retried plain POST can charge twice or create a duplicate.
- Retry transient errors only (I/O, timeout, 5xx), with bounded attempts and backoff. Never retry a 4xx.
- No fallback that turns a failed write into a success: an empty object, a default, or `null`.

## 2. A timeout is an unknown outcome, not a failure

Once a write has been sent, a timeout, connection reset or 5xx means "maybe done". Record the operation as `PENDING` and resolve it by querying its status (same idempotency key) or by reconciliation. Only a definite answer ("declined", a business 4xx) may trigger cancel, refund or compensation.

## 3. Timeouts fit inside the caller's deadline

Every outbound call has connect and read timeouts. `attempts × (connect + read) + backoff` must stay below the inbound request timeout and the gateway/proxy timeout. Otherwise the client gets a 504 in the middle of your retries, and its own retry comes on top of them.

## 4. After the point of no return: finish, don't abandon, don't fake

Once money has moved, or another irreversible external action has happened:

- The remaining local steps (mark paid, write the outbox row) must not depend on the client still waiting. They don't run on the request's cancellation and have their own bounded timeout.
- If those steps fail, don't report "failed" as if nothing happened, and don't swallow the error either. Persist the state (pending or outbox), let reconciliation finish it, and answer "accepted, processing" (202). An error that is recorded and resolved is not a swallowed one.

## 5. Side effects follow the commit

Messages, emails and HTTP calls caused by a DB change go out after the commit: through an outbox row in the same transaction, or from an after-commit hook. They never go out before the commit. Never write the outbox row in a separate transaction: the event then survives the rollback of the change it announces.

## 6. Ownership is checked against the database, fail closed

- The caller's identity comes from the verified token or session, never from the body, query or path.
- The owner comes from the stored row. Filter in the query (`WHERE id = :id AND owner_id = :caller`) or compare right after loading, before any use.
- A missing claim, missing tenant or unknown role means deny.
- Someone else's id and a nonexistent id get the same 404, so ids can't be probed. Answer 403 only when the caller is entitled to know the resource exists (same tenant, insufficient role).

## 7. Writes report what actually happened

- For an UPDATE/DELETE by id, check the affected row count. `0` means 404 or 409, not success.
- Compare emails and usernames case-insensitively: normalize on write, or `lower()` on both sides with a matching index.
- An unknown field in a request body gets a 4xx (400; 422 in FastAPI), never a silent drop. Tolerant reading applies only to responses we consume.

## In Java

- **1–3:** `standards/architecture.md` § Resilience. Resilience4j `retry-exceptions`, no fake-success fallback, connect/read timeouts on the client's request factory. `@TimeLimiter` only on `CompletionStage`.
- **4:** Spring MVC doesn't interrupt the request thread when the client disconnects. The real risk is a rollback *after* the charge: an external call inside a `@Transactional` method whose later step throws leaves the money taken and the order row gone. So commit the order before charging, and record the result in a separate short transaction. In WebFlux a disconnect cancels the reactive chain, so hand post-charge steps to an outbox or a separate scheduler.
- **5:** `@TransactionalEventListener(phase = AFTER_COMMIT)` for best-effort side effects. For an outbox writer, `Propagation.MANDATORY`, never `REQUIRES_NEW` (`rules/jpa_patterns.md`).
- **6:** Take the caller from `@AuthenticationPrincipal` or the `SecurityContext`. Use `findByIdAndOwnerId(id, callerId)`, where `Optional.empty()` means 404.
- **7:** `@Modifying` queries return `int`. Turn `FAIL_ON_UNKNOWN_PROPERTIES` on for our API (`rules/rest_controllers.md` § 7). Use an Idempotency-Key with an atomic claim (§ 9).
