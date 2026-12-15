# Changelog

All notable changes to Claude Standards will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- `context.template.md` for project initialization
- `/deploy` skill for Docker deployment
- `/frontend` skill for React/Vite/PrimeReact development
- Document numbering automation (`scripts/next-doc-number.sh`)
- `scripts/next-doc-number.bat`: the same numbering on Windows without bash (`.claude\scripts\next-doc-number.bat docs\01_change_plans`), as in the Go, Python and Node.js packs
- Team onboarding presentation in `docs/`
- **`rules/critical_invariants.md`** (~4.5 KB, `paths: **/*.java`): seven invariants behind the costliest production defects. It overrides any example elsewhere:
  - retry only what is safe to repeat;
  - a timeout is an unknown outcome;
  - timeout budgets;
  - finish after the point of no return;
  - side effects after commit;
  - ownership checked against the DB, with the same 404 for foreign and missing ids;
  - writes report row counts and reject unknown fields.

  The invariant text is identical in the Java, Go and Python packs; only the "In Java" section differs. `agents/security-auditor.md` points to § 6.
- **Lessons loop:**
  - `behavioral_patterns.md` § Review Findings → Rules → Checks: a defect that reached review, QA or production gets a check (strongest), a `rules/project/` rule or a Lessons line, in the same change as the fix.
  - `context.template.md` § Lessons Learned. `behavioral_patterns.md` already pointed at it, but the section was missing.
  - `agents/code-reviewer.md`: new "Prevent the class" output section.
  - `CLAUDE.md` sends project rules to `rules/project/`.
- **`.claude/TEMPLATE_VERSION`** (setup): records the clauderules commit, date, branch, install date and languages, plus whether the install had uncommitted local edits (setup warns about those). Updates print the previous commit.
- **Setup updates replace only the template's files.** The project's are not touched: `context.md`, `settings*.json`, `githooks.env`, `rules/project/`, `skills/project-*/`, `agents/project-*.md`, and top-level entries the template does not ship (`agent-memory/`, `commands/`, `worktrees/`). The replaced files are copied to a backup folder first (path printed), and files missing from the new `.claude/` are listed. `--yes` / `-Yes` for updates without a prompt. Without a terminal and without the flag, setup stops instead of deleting anything. It refuses a missing target folder, the clauderules repository itself and a `.claude` that is a link.
- **Git hooks** (`githooks/`), activated once per clone by `scripts/install-git-hooks.sh` (local `core.hooksPath`; `--check`, `--force`, `--uninstall`):
  - pre-commit: Spotless check when the build configures Spotless;
  - pre-push: `mvn test` / `gradle test` (with the wrapper when there is one).

  A missing tool blocks with a message, never a silent pass. Hooks that were active before (`.git/hooks`, a global or replaced `core.hooksPath`) keep running after ours. `.claude/githooks.env` replaces the checks or limits pre-push to some branches. `scripts/settings.example.json` gets a SessionStart hook that reminds Claude when the hooks are not active; Claude asks before activating them. `workflow.md` § Hooks on commit and push.
- `templates/ci/github-actions.example.yml` (copy to `.github/workflows/ci.yml`): Temurin 21 with the Maven cache, `mvn verify` (the wrapper when the repository has one) with Testcontainers on the runner's Docker, for pull requests and pushes to `main` / `develop` / `release/**`; on a red build the surefire / failsafe reports are attached as an artifact. The header explains how a branch ruleset makes the `Build and test` check the gate.
- **`.claude/.gitattributes`**: the hooks and scripts (`*.sh`, `*.py`, `githooks/*`) and `githooks.env` stay LF in every checkout of the project, also on Windows with `core.autocrlf=true`; bash on Linux and macOS fails on CRLF (`$'\r': command not found`). Setup installs it and replaces it on update; attributes of the project's own belong in the root `.gitattributes`.
- **`/summary`** (`skills/summary/SKILL.md`, the same in every pack): writes `summaries/######-<slug>.md` for a commit (`HEAD` unless the user names another) from `templates/commit-summary.template.md`: hash, author, date, branch, the message, a summary written from the diff, the impact checklist, and the change plan and implementation log the commit implements. It never stages or commits the file. `CLAUDE.md` and `workflow.md` offered `/summary` before, but no pack shipped it. The template's Related lines now take those documents' paths (`{CHANGE_PLAN}`, `{IMPLEMENTATION_LOG}`) instead of the summary's own number, which numbers `summaries/`, not `docs/`.
- **Three more defect classes from the review findings**, each in the rule that loads with the code it concerns:
  - `rules/testing.md` § Assertions That Cannot Fail: an assertion inside an `if`, an `Optional.ifPresent` or a loop over a possibly empty list never runs when the subject is missing, and the test passes. Assert existence and size first.
  - `rules/rest_controllers.md` § Errors are not cached: every error response carries `Cache-Control: no-store`; a CDN or proxy otherwise serves a cached 404 or 503 after the cause is fixed. `@Cacheable` never keeps a fallback that stands in for a failure.
  - `rules/java21_spring4.md` § Background Work Must Not Die Silently: where an exception stops a worker unnoticed (`scheduleAtFixedRate`, an unread `Future`, a consumer thread, `@KafkaListener` defaults) and what to do instead.
- **Destructive command guard** (`scripts/destructive-command-guard.sh`, wired in `scripts/settings.example.json` for the Bash and PowerShell tools):
  - blocks what cannot be undone: a force-push or remote branch delete, `git reset --hard`, `git clean -f`, `checkout` / `restore` of the whole tree, `rm -r` of a root, home or working folder, `DROP` / `TRUNCATE` / `DELETE` without `WHERE` through a SQL client, `flyway clean`, `Format-Volume`;
  - asks the user first before a recursive delete outside build output and temp folders, `docker compose down -v`, `docker ... prune`, `kubectl delete`, `terraform destroy`, `git branch -D` and the like.

  Pure bash, no jq or Python: it runs before every shell command. Setup names it among the hooks a kept `settings.json` does not wire. `workflow.md` § Hooks on commit and push.
- **`rules/investigation_discipline.md` Rule 4**: no "done", "fixed" or "tests pass" without a command run after the last edit; a table of claims and the evidence each needs (a regression test proves itself red-green, a subagent's "done" is checked against the diff). `behavioral_patterns.md` § Failure Modes to Avoid, item 20, points to it.
- **`/diagnose`** (`skills/diagnose/SKILL.md`): root-cause a bug or a failing, flaky or slow test. First a command that goes red on the bug (a failing test, curl, a replayed payload, `git bisect run`, a thread dump or JFR recording), then one hypothesis at a time, the fix at the root, and the loop kept as the regression test. Three failed fixes stop the attempt and put the design in question. `workflow.md` § Fixing a Bug points to it.
- **`/change-review`** (`skills/change-review/SKILL.md`): three fresh-context reviewers in parallel. Spec checks the diff against its change plan (missing, unasked, wrong), then the commit messages and the completion report as claims. Standards checks the project's rules, a smell baseline, and removed code that carried a contract. Verification gaps looks for changed behaviour that no test would catch, and for the other code paths with the same shape as a fixed defect, including those the plan defers. Each finding is tagged introduced or pre-existing; a pre-existing one does not block the completion report unless the plan set out to fix it. Every finding is verified before the report; the skill never edits code. New step 7 of `workflow.md` § Change Process, before the completion report.
- **`templates/change-plan.md`**: the change plan gets a goal, "Must Be True When Done" (observable truths worked back from the goal, each with the test or command that proves it), "Must Not Happen" (prohibitions with their checks), steps that name the truths they serve (process steps such as docs, commit and rollout are marked as such), and Out of Scope. `workflow.md` § For Significant Changes:
  - new step 3 checks the plan before it is shown: coverage, scope creep and silent scope reduction, step detail, order, real checks, and no conflict with `rules/critical_invariants.md`, the ADRs, `rules/project/` and the Lessons Learned. A large plan goes to a fresh-context subagent;
  - the completion report lists each truth with the check run after the last edit;
  - Fast Track's inline plan gets a `DONE WHEN:` line.

  `/change-review`'s Spec reviewer checks each truth and prohibition against the diff.
- **`rules/testing.md`**: § What to Mock (the system boundary only; own mappers, validators and domain classes stay real), § Test Anti-Patterns (coupled to the implementation, tautological, mock drift, over-specified) and § Test-First Changes (red on the assertion first, one behaviour at a time instead of horizontal slices, seams agreed before the tests, refactor only on green). `agents/test-writer.md`: its unit-test example no longer stubs the mapper and asserts the stub.
- **`/grill`** (`skills/grill/SKILL.md`, the same in every pack): settles the decisions of a large or vague request before its change plan. It works a design tree in rounds of numbered questions, each with a recommended answer that "yes" accepts, and looks facts up in the code instead of asking. It ends when no open decision is left and the user confirms the shared understanding. The closing summary gives each decision the check that will show it (one that can fail), and lists what was carried over from an existing plan without a question and the facts the code corrected; the decisions go into the change plan or an ADR. `workflow.md` § Adding a New Feature points to it.
- **`/handoff`** (`skills/handoff/SKILL.md`, the same in every pack): writes the goal, the branch state, what is done with its evidence, next steps, decisions and dead ends to a file in the OS temp folder, so a fresh session can continue. It points to the plan and ADRs instead of copying them and redacts secrets. Includes how a session picks a handoff up: check the state first, treat Done as claims.

### Changed
- **Rules are path-scoped.** Claude Code auto-loads every file in `.claude/rules/`, so all ~230 KB of rules used to enter every session regardless of the complexity tier. File-specific rules now carry `paths:` frontmatter and load only with matching files; only `investigation_discipline.md` stays always-on.
- Reference documents moved `rules/` → `standards/` (not auto-loaded, read per tier or task): `architecture.md`, `design_principles.md`, `design_patterns.md`, `microservice_quality_standard.md`, `subagents_guide.md`. All references updated.
- `rules/java_security.md` → `standards/java_security.md`. Without `paths:` it entered every session (~12 KB); now `/security` and the `security-auditor` agent read it, and `CLAUDE.md` lists when.
- `CLAUDE.md` complexity tiers now govern `standards/` only; the "Also load" column of Auto-Detection removed (rules arrive via `paths:`).
- **QA commit gate (`scripts/pre-commit-verify-hook.sh`) rewritten with an explicit failure policy.** It blocks (exit 2) only when the lint finds ERRORs or when it cannot run (no working Python 3.8+, linter crash), and the message says which case it was. It never passes silently. Fixed: a silent pass when `jq` was missing (Python is now the fallback); a false block from the Windows Store `python3` stub; missed `git -C <dir> commit` / `git -c k=v commit` / `git --no-pager commit`; false positive on `git commit-tree`; non-ASCII staged paths. Compatible with bash 3.2. Known gaps (commits made through MCP tools, `git commit -a`) are documented in the script header.
- `scripts/settings.example.json` runs the hook through `bash`, so it no longer depends on the executable bit.
- **Setup installs `.claude/settings.json`** from `scripts/settings.example.json` when the project has none. An existing `settings.json` / `settings.local.json` is kept byte-for-byte across updates (the `.claude/` refresh used to delete them). If it lacks the commit-gate hook, setup prints a notice.
- Distributed by `setup.sh` / `setup.ps1` from a clone of clauderules (instead of a git submodule)
- `context.md` → `context.template.md` (template for projects)
- The QA commit gate also blocks a `git commit` / `git push` that skips the git hooks (`--no-verify`, `commit -n`, a `core.hooksPath` override): if a hook fails, Claude fixes the cause or tells the user.
- `setup.sh` runs on bash 3.2 (macOS default): no associative arrays, no `${var^}`. Reference rewriting runs one sed program per file; a three-language install in Git Bash went from over two minutes to under one.
- The packs' `README.md`, `CHANGELOG.md`, `docs/` and `setup-claude.sh` are no longer installed into projects.
- Polyglot setup also copies the secondary language's config and CI templates (`Dockerfile`, `.golangci.yml`, `templates/ci/`, ...), prefixed on conflict; identical templates are kept once.
- Polyglot setup: the `CLAUDE.md` section of a secondary language lists its standards. The primary's `CLAUDE.md` lists only its own, so it never sent Claude to the secondary's `coding_standards_go.md` or its `standards/`. Setup now copies the rows on them from the secondary's own `CLAUDE.md` (when to read each file, what a complexity tier reads up front), under the installed names (`standards/go_architecture.md`).
- Polyglot setup: the auto-detection rows that `CLAUDE.md` gets for a secondary language name its skills as installed. Under a primary without a skill of that name, such as .NET, which has no role skills, Java's backend skill is `/backend`, and the rows no longer say `/java-backend`. The section's examples name only files the install has. Shared files that differ only in line endings are kept once: in a Windows clone the .NET pack is LF and the other packs CRLF. Under .NET, whose `workflow.md` and `behavioral_patterns.md` are other documents, Java's versions come in beside them as `workflow_java.md` and `behavioral_patterns_java.md` when Java's files name a section .NET's lack, and those files point there.
- **`scripts/next-doc-number.sh` needs the folder** (`./scripts/next-doc-number.sh docs/01_change_plans`). Without it, it prints the usage and exits 1. It used to number the current folder. The script is the same in all three packs, and `tools/sync_shared.py` keeps it that way.
- `behavioral_patterns.md` has the same shared part as the Go, Python and Node.js packs, kept identical by `tools/sync_shared.py`. The Java parts moved to § In Java at the end: the 4-Tier examples, § Versions (was § Ecosystem Version Awareness (Java-specific)) and § Secrets in config. § Classifier-First names skills that every pack ships and the complexity tiers of `context.md` (simple / standard / advanced).
- Polyglot setup installs a skill once when every pack ships it the same (`/summary`, `/qa-verify`, `/qa-plan-review`), as it does with shared rules. A secondary language no longer adds `/go-summary` or `/py-qa-verify` beside the primary's.

### Removed
- **Install with git subtree** (`setup-claude.sh` and the subtree instructions in the READMEs). It gave a different `.claude/` from setup's: no `settings.json` (so no QA commit gate), no `TEMPLATE_VERSION`, the pack's `README.md`, `CHANGELOG.md` and `docs/` inside `.claude/`, Java only, no polyglot. It also needed a split branch per pack (`git subtree split`), which was never published. Setup installs and updates; a project added with `git subtree add` runs setup once (Upgrade Notes).

### Fixed
- **Polyglot setup sent the secondary language's files to the primary's.** References were rewritten only in the files that got a prefix. With Java as the secondary language, the files that kept their names (`rules/rest_controllers.md`, `rules/jpa_patterns.md`, `/deploy`, `/frontend`, `/audit`, `agents/jpa-reviewer.md`) still pointed at the primary's `rules/api_docs.md`, `standards/architecture.md`, `/devops`, `/backend`, `/security`. Setup now rewrites every file it copies from a secondary language, and the rewrite is anchored:
  - a path only where it starts or after `.claude/`: `qa/skills/qa-verify/SKILL.md`, a path in the clauderules repository, used to become `qa/skills/java-qa-verify/SKILL.md`;
  - a skill only as a `/name` command (after a space, a backtick, `(` or `[`) or as a `skills/name/` path, never inside another path (`config/security` in Java's quality standard used to become `config/java-security`);
  - a renamed skill or agent gets its new `name:` in the frontmatter only; YAML examples in the body keep theirs.
- `setup.ps1` re-encoded `context.md` on every update and added a BOM. The file is now restored byte for byte.
- **Examples that taught defects:**
  - `standards/architecture.md` § Resilience:
    - It retried a plain POST, turned failures into `ExternalResponse.empty()`, put `@TimeLimiter` on a synchronous method, and set a backoff multiplier without `enable-exponential-backoff`.
    - Now retries are limited to idempotent or keyed calls, with no fake-success fallback. A timeout counts as an unknown outcome (pending + status check), and the example shows a timeout budget.
  - `standards/microservice_quality_standard.md` and `/audit` scored "retry on every external call" as good. A retried non-idempotent call is now a finding.
  - `rules/jpa_patterns.md` recommended `REQUIRES_NEW` for outbox writes, which produces phantom events; now `MANDATORY`. `restore()` returned `void`; the row count is now checked.
  - `standards/design_patterns.md` Observer sent email from a plain `@EventListener` inside the transaction; now `@TransactionalEventListener(AFTER_COMMIT)` + `@Async`.
  - `rules/rest_controllers.md`:
    - It contradicted itself on `FAIL_ON_UNKNOWN_PROPERTIES`. Now an unknown request field is a 400, and only consumed responses are tolerant.
    - Its Idempotency-Key flow had a check-then-process race; now the key is claimed atomically.
    - Removed the dangling `api_governance.md` reference.
- **Broken references in the agents and rules:**
  - `agents/code-reviewer.md` cited `rules/coding_standards.md`; the file is `coding_standards.md`.
  - `agents/test-writer.md` and `rules/dto_patterns.md` cited `rules/testing_patterns.md`, which no pack has; the test writer now builds on `rules/testing.md`.
  - `agents/security-auditor.md` recommended SQLAlchemy's `text()` for native queries (now bind parameters: `setParameter`, `@Query` with `@Param`, `?` in `JdbcTemplate`) and sent compliance questions to `rules/security_compliance.md` of a pack that does not exist (now to the parent, as an open question for the team).
- `rules/critical_invariants.md` § 7 said an unknown request field gets a 400, which contradicted the Python rules: FastAPI answers 422. Now a 4xx (400; 422 in FastAPI). The invariant text stays identical in the three packs.
- QA commit gate (`scripts/pre-commit-verify-hook.sh`): a commit message that mentions `-n`, `--no-verify` or `core.hooksPath` inside plain quotes (`-m "..."`) no longer blocks the commit. `-n` in a flag group (`git commit -an`, `-nm "..."`) now blocks like `-n` alone. It used to slip through.
- Setup, polyglot: `setup.ps1` appends its `CLAUDE.md` section in the file's own line endings. It used to add CRLF to an LF file. The section now has the same characters as `setup.sh`'s, and `TEMPLATE_VERSION` no longer reads a clauderules clone that has no commit yet. Both scripts' summaries name both prefixes (`go_` on rules, standards and templates, `go-` on skills and agents).
- `/qa-verify` called the QA commit gate (`scripts/pre-commit-verify-hook.sh`) CI enforcement. It is a Claude Code hook: a commit made outside Claude is not checked. The skill now says so (the same in all three packs).

## [1.0.0] - YYYY-MM-DD

### Added
- Initial release
- Core skills: backend, qa, devops, security, api-design
- Rules: architecture, design_principles, design_patterns, java21_spring4, maven, testing, api_docs, docker
- Workflow documentation with change plan process
- Coding standards for Java/Spring projects
- Behavioral patterns for Claude Code interaction

---

## Version History Summary

| Version | Date | Highlights |
|---------|------|------------|
| 1.0.0 | TBD | Initial release with 7 skills, 8 rule docs |

---

## Upgrade Notes

### Upgrading an older install (manual copy or git subtree)

Run setup from a clone of clauderules, then review `git status` and commit `.claude/`:

```bash
./setup.sh java /path/to/project
# Windows: .\setup.ps1 -Languages java -TargetProject C:\path\to\project
```

Setup keeps the project's files (`context.md`, `settings.json`, `settings.local.json`, `githooks.env`, `rules/project/`, `skills/project-*/`, `agents/project-*.md`) and replaces the template's, after copying them to a backup folder (path printed). What older versions put into `.claude/` and setup no longer installs (`README.md`, `CHANGELOG.md`, `docs/`, `setup-claude.sh`) is removed and listed. A project without `settings.json` gets one, which turns on the QA commit gate. A `.claude/` added with `git subtree add` is updated the same way from then on; `git subtree pull` no longer applies.
