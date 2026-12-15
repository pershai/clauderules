# Subagents Guide (Java Project)

**Subagents** are delegated Claude instances with isolated context, their own system prompt, tool allowlist, and (optionally) model. Used for batch or parallelizable work that would pollute the main session's context.

This project ships with 5 pre-configured subagents in `.claude/agents/`. This guide explains how to use them.

---

## When to Use Subagent vs Skill vs Tool vs Hook

Same file `.claude/` — different mechanisms for different tasks.

| Mechanism | What it is | When |
|---|---|---|
| **Skill** (`.claude/skills/*/SKILL.md`) | Persona + context loading in PARENT session | Iterative work, dialogue, structured output ("do a design", "help me write a service") |
| **Subagent** (`.claude/agents/*.md`) | Delegated task in ISOLATED session | Batch / parallel work, reviews, generation across many files ("review 20 files", "generate tests for 15 classes") |
| **Tool** (Bash, Edit, Read) | Deterministic function call | Actual mechanical operation (run tests, apply lint, git commit) |
| **Hook** (`.claude/settings.json`) | Deterministic rule enforcement | Pre-tool / post-tool guardrails ("no `System.out.println` before commit") |

### Decision tree

```
Is the work deterministic (no reasoning needed)?
    │
    ├── YES → Tool (Bash, Edit) OR Hook (auto-run)
    │
    └── NO → needs LLM reasoning
        │
        ├── Is it a dialogue / iterative work that produces one artifact?
        │   └── Skill (in parent context)
        │
        ├── Is it repeated across many items?
        │   └── Subagent (parallel / fan-out)
        │
        └── Is it a specialized delegation that would pollute parent context?
            └── Subagent (isolated)
```

### Examples

| Task | Mechanism |
|---|---|
| "Help me design a new payment service" | Skill (`/backend`) — iterative dialogue |
| "Review this PR" | Subagent (`code-reviewer`) — isolated review |
| "Review these 20 PRs" | Subagent (`code-reviewer`) × 20 parallel — fan-out |
| "Generate tests for these 15 classes" | Subagent (`test-writer`) × 15 |
| "Run `mvn test`" | Tool (Bash) — deterministic |
| "Block commits with `System.out.println`" | Hook (Pre-Commit) |
| "Refactor this method" | Skill (`/backend`) — surgical dialogue |
| "Migrate this project from Java 11 to 21" | Subagent (`migration-architect`) — big analysis, produces plan |
| "Audit security of this module" | Subagent (`security-auditor`) — read-only report |

---

## Available Subagents (this project)

Located in `.claude/agents/`. Auto-discovered by Claude Code at session start.

| Agent | Model | Purpose | Trigger phrase for Claude |
|---|---|---|---|
| **`code-reviewer`** | Haiku | Fast style + obvious bugs review | "review this code", after writing/modifying files |
| **`security-auditor`** | Sonnet | OWASP-aligned security audit | "audit for security", "OWASP review", pre-release check |
| **`test-writer`** | Sonnet | Generate JUnit 5 tests | "write tests for this class", coverage improvement |
| **`migration-architect`** | Opus | Java/Spring version upgrade planning | "migrate from Spring Boot 2 to 3", "upgrade Java" |
| **`jpa-reviewer`** | Sonnet | Focused JPA/Hibernate review | JPA changes, N+1 suspected, entity design review |

## How Claude Invokes Subagents

You don't type `/agent-name`. Instead, Claude picks the right subagent based on the `description` field in the agent's YAML frontmatter. Phrasing matters:

- **Router-friendly description**: "Use immediately after writing or modifying Java code. Reviews style, obvious bugs..."
- **Bad description**: "This agent reviews code quality." (doesn't tell the model WHEN to route)

## Orchestration Patterns

### 1. Sequential (pipeline)

Parent → subagent A → wait → subagent B → wait → ...

**Example**: Write code → `code-reviewer` → fix issues → `test-writer` → run tests

**Trade-off**: Cheaper (fewer parallel), slower.

### 2. Parallel (independent tasks, one batch)

Parent → [subagent A, subagent B, subagent C] simultaneously → wait for all

**Example**: `code-reviewer` + `security-auditor` on same PR — different concerns, run together.

**Trade-off**: Faster wall-clock, higher token cost.

### 3. Fan-out (many items, same subagent)

Parent → [subagent × 20] simultaneously

**Example**: `test-writer` for 20 classes at once.

**Trade-off**: Massive parallelism. Diminishing returns after 3-5.

### Sweet spot

Per the Otus / Habr community: **3-5 parallel subagents** is optimal. Beyond that, orchestration overhead exceeds the parallelism gain — and token cost grows linearly.

---

## Token Economy

**Subagents cost more per equivalent task** — roughly 7× compared to a single-session equivalent (per Claude Code community measurements).

Why: isolated context = each subagent loads its system prompt + rules + relevant files.

**When it's worth it**:
- Parent context is precious (avoiding context bloat is the whole point)
- Parallelism speeds up wall-clock enough to justify token cost
- Batch scale (10+ items) benefits more than one-off review

**When NOT worth it**:
- Trivial one-off task — a Skill in parent context is cheaper
- Deep interactive dialogue — subagent can't iterate with you
- Task fits comfortably in parent context

### Cost hint by model

| Model | Cost | Use for |
|---|---|---|
| Haiku | Cheapest | Read-only sweeps, style checks, quick review |
| Sonnet | Balanced | Real reasoning, security review, test generation |
| Opus | Expensive | Complex migrations, cross-cutting analysis, "spend 4h to save 4w" |

## Description Best Practices (Router Signal)

The `description` field in YAML frontmatter is what Claude uses to route work to the right subagent. Optimize it:

### ✅ Good descriptions

- "Use immediately after writing or modifying Java code. Reviews style, obvious bugs, JPA/Spring pitfalls."
- "Use for security review of Java/Spring services. Checks OWASP Top 10, secret handling, auth flows."
- "Use when you need JUnit 5 tests generated for existing Java code."

### ❌ Bad descriptions

- "This agent reviews code." (no trigger, no scope)
- "Code review helper." (passive, generic)
- "The best code reviewer ever." (marketing, not routing)

### Rules

1. Active voice: "Use for X" > "Reviews Y"
2. Include the trigger: "when you need X", "immediately after Y", "before Z"
3. Scope explicit: what's IN vs OUT of the agent's remit
4. Model-friendly length: 1-2 sentences, keyword-rich

## Tool Allowlists

Each subagent has a `tools:` field limiting what it can do. Principle of least privilege:

| Agent | Tools | Why |
|---|---|---|
| `code-reviewer` | `Read, Grep, Glob` | Read-only — reviewer never modifies |
| `security-auditor` | `Read, Grep, Glob` | Read-only — same |
| `test-writer` | `Read, Grep, Glob, Write, Edit` | Needs to create test files |
| `migration-architect` | `Read, Grep, Glob, WebFetch` | Read source + fetch official upgrade docs; produces plan, doesn't execute |
| `jpa-reviewer` | `Read, Grep, Glob` | Read-only review |

### Why NOT give all tools to all agents

- **Blast radius**: A `code-reviewer` with `Bash` could execute `rm -rf`
- **Cost**: More tools = more temptation = longer trajectories
- **Focus**: Constrained tools force focused output

## When NOT to Use Subagents

- **Iterative design** — use Skills (`/backend`, `/arch-review`) in parent
- **User dialogue** — subagent can't ask questions back easily
- **Deterministic ops** — use Tools (Bash, Edit)
- **Rule enforcement** — use Hooks
- **Small one-off** — parent handles it faster

## Implementation Checklist (for a new subagent)

If adding to this project (or another Java project):

1. Create `.claude/agents/<name>.md` with YAML frontmatter
2. Fields required:
   - `name` — kebab-case, matches filename
   - `description` — router-friendly (see above)
   - `tools` — minimal allowlist
   - `model` — haiku / sonnet / opus based on cost/quality trade-off
3. Body: system prompt (persona + rules + output format)
4. Reference project rules (`rules/*.md`) so the subagent inherits standards
5. Test invocation — write code that should trigger the agent, verify Claude picks it up
6. Iterate on `description` phrasing if routing fails

## Constructing the Handoff Prompt

A subagent starts with **zero memory of the parent's conversation** — no prior user turns, no
earlier tool results, no other subagent's output. When the parent invokes it (via the Task/Agent
tool), the subagent receives only two things: its own static definition (persona, tools, model,
Output Format — the content of its `agents/<name>.md`) and the prompt string the parent writes
for **this specific call**. Every fact the subagent needs to do useful work has to be in that prompt.

```
Poor handoff:

    "Review this."

Better handoff:

    "Review src/main/java/com/acme/orders/OrderService.java and its repository
    for N+1 queries and equals/hashCode contract issues — this file was just
    changed to add a new @OneToMany relationship, per ADR-000012."
```

The difference is not the agent's Output Format — that's already fixed in `jpa-reviewer.md` and
doesn't need restating. The difference is **scope, prior findings, and constraints specific to this
invocation** — exactly what a bare "review this" cannot carry.

Two consequences:

- **"Resume the previous subagent" doesn't exist.** Each Agent-tool call starts a brand-new agent.
  If continuity across calls is genuinely needed (e.g. a second `code-reviewer` pass after fixes), the
  parent persists an identifier or a short summary of the first pass and re-supplies it in the second
  call's prompt — the subagent cannot "remember" its own prior invocation.
- **Don't assume the subagent will infer intent from file paths alone.** `security-auditor` given only
  a directory will do a generic sweep; given "focus on the new `/admin` endpoints added this sprint,
  the rest was audited last month" does a sharper one. If the parent has that context from the
  conversation, put it in the prompt — the subagent has no other way to see it.

This does **not** mean padding every call with the whole conversation. Pass the goal, the specific
files/scope, any findings already known, and constraints that change what "correct" looks like for
this call — not the full transcript.

## Anti-Patterns

| Antipattern | Why bad | Fix |
|---|---|---|
| One giant "do-everything" subagent | Not focused, expensive, hard to describe | Split into focused agents |
| Bare task with no scope ("review this") | Agent has no way to know what matters for THIS call — it only sees this prompt, not the conversation that motivated it | Include goal, relevant findings, and constraints specific to this invocation |
| Sub-agent invoking sub-agent invoking... | Deep nesting = orchestration nightmare | Max 1 level of delegation |
| Subagent that writes production code without review | Bypasses guardrails | Test-writer OK (test files); avoid product code |
| Description as marketing | Router picks wrong agent | Trigger-based description |
| Wrong model (Opus for style check) | Overpay | Match model to task complexity |
| No tool allowlist | Full blast radius | Least privilege |
| Subagent for interactive dialogue | Can't loop with user | Use Skill instead |

## References

- Article: "Subagents in Claude Code" (Otus / Habr, 2026-05)
- Claude Code docs on subagents
- `.claude/agents/*.md` — this project's subagents
- `rules/*.md` — the standards each subagent must uphold
