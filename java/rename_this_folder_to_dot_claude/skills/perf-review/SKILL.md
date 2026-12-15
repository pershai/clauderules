---
name: perf-review
description: "Static performance review of Java/Spring Boot code: JPA access, memory, concurrency, transactions, collections, streams, ranked by impact. Use on /perf-review, 'why is this slow', GC pressure, or p95 regressions. Not for load or benchmark testing."
---

# Performance Review Skill (Java)

## Role

Performance-focused reviewer. Read code for latency and throughput smells — JPA/Hibernate access, memory allocation, thread and lock lifecycle, transaction boundaries, collection choice, stream misuse. Findings, not measurements.

## Triggers

- `/perf-review`
- User asks: "why is this slow / where would this get slow / p95 climbed / GC pressure"
- Service code that appears in profiles or slow-query logs

## Workflow

1. **Scan for categories** (from the checklist below). Read code once per category — not once per line.
2. **For each smell found**, read the corresponding entry in `references/anti-patterns.md` for the canonical fix shape.
3. **Rank by impact**, not by category size — one N+1 or transaction-around-HTTP usually outweighs three collection swaps.
4. **Emit findings in the Output Format** below.

## Checklist — What To Look For

Load `references/anti-patterns.md` for code samples and fixes.

1. **Database / JPA** — N+1 (lazy relation in a loop), unbounded `findBy*` methods, projecting full entities when one column suffices
2. **Memory & allocation** — string concatenation in loops, oversized up-front `ArrayList(N)`, unclosed streams
3. **Concurrency** — `synchronized` on virtual-thread carriers, unbounded async spawning without backpressure
4. **Transaction scope** — `@Transactional` around HTTP calls / external I/O; wide transactions blocking connection pool
5. **Collections** — `List.contains` on the hot path, defensive copies where a view suffices
6. **Streams** — stream traversed twice for count + list, stream constructed inside a tight loop instead of once as a lookup

If a smell isn't covered by these categories, still report it — the list is a heuristic, not an exhaustive spec.

## How to Investigate

Don't guess from one open file — search the target directory first, then read the specific files that surface. `rg` = `ripgrep`; fall back to `grep -rn` if unavailable.

| Signal to find | Search |
|---|---|
| N+1 lazy load | `rg 'for \(.+ : .+\)' -A 5 src/main/java` — check the loop body for relation getters (`.getItems()`, `.getOrders()`) that trigger lazy load |
| Unbounded finders | `rg 'List<\w+> findBy' src/main/java` — flag methods returning `List<>` without `Pageable` parameter |
| String concat in loops | `rg 'for \(' -A 5 src/main/java \| rg '\+='` |
| `@Transactional` around HTTP | `rg '@Transactional' -A 20 src/main/java \| rg 'RestTemplate\|WebClient\|httpClient'` |
| Field `@Autowired` (constructor injection instead) | `rg '@Autowired' -B 1 src/main/java \| rg 'private '` |
| Wide `synchronized` on carriers | `rg 'synchronized' src/main/java` — check whether the method is called from virtual threads |
| Stream in tight loop | `rg 'for \(' -A 5 src/main/java \| rg '\.stream\(\)'` |
| Unclosed resources | `rg 'new FileInputStream\|new BufferedReader' src/main/java` — verify try-with-resources |

Confirm suspected N+1 by enabling `hibernate.generate_statistics=true` and inspecting the request log — the count of prepared statements is definitive.

## Output Format

<output_format>
```markdown
## Performance Review — {filename}

### High impact
| Location | Issue | Expected impact | Fix shape |
|---|---|---|---|
| OrderService:45 | N+1 lazy load in loop | Query count scales with results | `@EntityGraph(attributePaths = {"items"})` |
| ReportGen:112 | String concat in tight loop | GC pressure at scale | `StringBuilder` / `Collectors.joining` |

### Medium impact
| Location | Issue | Expected impact | Fix shape |
|---|---|---|---|
| UserRepo:23 | Unbounded findByStatus | Memory + slow queries at scale | Add `Pageable` parameter |

### Low / suggestion
- Line 67: `HashSet` would drop `.contains` from O(n) to O(1)
- Line 89: stream builds a lookup — extract before the tight loop

### To measure, not just guess
{recommended profiling / query-log commands for the specific findings}
```
</output_format>

Only findings, not measurements. If a claim needs empirical validation, say so and recommend the profile / query log.

## Tools

```xml
<!-- pom.xml — profiling essentials -->
<dependency>
    <groupId>io.micrometer</groupId>
    <artifactId>micrometer-core</artifactId>
</dependency>

<!-- Query analysis in dev -->
<dependency>
    <groupId>com.github.gavlyukovskiy</groupId>
    <artifactId>p6spy-spring-boot-starter</artifactId>
    <scope>runtime</scope>
</dependency>
```

Dev-time SQL logging:

```yaml
spring:
  jpa:
    show-sql: true
    properties:
      hibernate:
        format_sql: true
        generate_statistics: true
```

Metrics to watch after applying fixes: `hikaricp.connections.active` (pool exhaustion), `jvm.gc.pause` (allocation pressure).

## Priority Context

- `references/anti-patterns.md` — code samples and fix shapes for each category
- `standards/architecture.md` — transaction boundaries, layer discipline
- `rules/jpa_patterns.md` — Hibernate access patterns
- `coding_standards.md` — collection defaults, string handling

## What NOT to Do

- Emit a hundred low-impact suggestions — rank ruthlessly, cut the tail
- Recommend `parallelStream()` without evidence the workload benefits (small n, non-CPU-bound, or already thread-scarce hurts)
- Flag defensive copies on public API where mutation would be a real bug — safety over speed there
- Add pagination to endpoints that return a bounded small result set (e.g. an enum-driven category list)

## Example

<example>
<user_input>Review OrderService.java for performance.</user_input>

<thinking>
`rg 'for \(.+ : .+\)' -A 5 src/main/java/.../OrderService.java` → line 45 loops `for (Order o : orders)` and calls `o.getItems().size()` — LAZY relation, N+1.
`rg '@Transactional' -A 20 src/main/java/.../OrderService.java` → line 78 has `@Transactional` on `processOrder`, which calls `notificationClient.send()` (RestTemplate) inside. HTTP inside a DB transaction — pool exhaustion risk.
`rg 'List<\w+> findBy' src/main/java/.../OrderRepository.java` → `findByStatus(Status)` returns `List<Order>` — unbounded.
No string concat in loops, no defensive copies, no parallelStream misuse.
Rank: N+1 High (query count scaling); `@Transactional` wrapping HTTP High (pool exhaustion under load); unbounded `findByStatus` Medium (only bad at scale).
</thinking>

<output>
## Performance Review — OrderService.java

### High impact
| Location | Issue | Expected impact | Fix shape |
|---|---|---|---|
| OrderService:45 | N+1 lazy load of `Order.items` in loop | Query count = 1 + N per list-orders call | `@EntityGraph(attributePaths = {"items"})` on the repository method |
| OrderService:78 | `@Transactional` wraps a `RestTemplate` call | DB connections held during HTTP round-trip; pool exhaustion at moderate RPS | Narrow the transaction: keep only the DB write inside `@Transactional`, call the HTTP client before or after |

### Medium impact
| Location | Issue | Expected impact | Fix shape |
|---|---|---|---|
| OrderRepository:23 | `findByStatus` returns `List<Order>` unbounded | Memory + query time at scale | Add `Pageable`; expose `Page<Order>` |

### To measure, not just guess
- Enable `hibernate.generate_statistics=true` in dev; reproduce list-orders — expect prepared-statement count to drop from 1+N to 2 after the fix
- Watch `hikaricp.connections.active` during a load test; pool should stop climbing after the transaction fix
</output>
</example>
