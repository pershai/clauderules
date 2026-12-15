# Development Workflow

## Core Principle

**Never make changes to files without explicit confirmation or request to implement.**

## Document Numbering (Auto)

All files in `docs/` subfolders **must** use the `######-<title>.md` pattern (the one exception is `04_quality_audits/`):

| Folder | Purpose |
|--------|---------|
| `00_adr/` | Architecture Decision Records |
| `01_change_plans/` | Change plans and completion reports |
| `02_implementation_logs/` | Implementation logs and notes |
| `03_testing_guides/` | Testing documentation and guides |
| `04_quality_audits/` | Service quality audits from `/audit` — named `YYYY-MM-DD_audit.md`, not `######-` |
| `05_bug_reports/` | Bug reports, one `######-<feature>/` folder per bug (see `rules/qa_workflow.md`) |
| `06_test_plans/` | Test plans, when the project keeps plans apart from reports (see `rules/qa_workflow.md`) |

### Determining the Next Number

**Option 1: Use the helper script**
```bash
./scripts/next-doc-number.sh docs/01_change_plans
# Output: 000006
```

**Option 2: Manual (if script unavailable)**
```bash
ls docs/01_change_plans/ | grep -E '^[0-9]{6}-' | sort | tail -1
# Take the number, increment by 1, zero-pad to 6 digits
```

### Rules for Claude

When creating any document in `docs/` subfolders:
1. Run the helper script OR scan the folder for the highest `######` prefix
2. Increment by 1 (start at `000001` if folder is empty)
3. Use format: `######-<short-descriptive-title>.md`

**Never reuse or skip numbers. Always use the next sequential number.**

## Change Process

Don't touch what is inside `.claude` folder without explicit request to update files specifically in the claude folder.

### For Architectural Changes

1. **Document the decision first**
   - Create an ADR: `docs/00_adr/######-<descriptive-title>.md`
   - Include:
     - Context and problem statement
     - Considered alternatives
     - Decision and rationale
     - Consequences (positive and negative)
     - Trade-offs and assumptions
     - Steps to implement (one line per step)

### For Significant Changes

1. **Analyze the issue/request**
   - Investigate the problem
   - Check affected files
   - Identify dependencies

2. **Create a change plan**
   - Location: `docs/01_change_plans/######-<short-descriptive-title>.md`, from `templates/change-plan.md`
   - Include:
     - Background and the goal
     - Must be true when done: observable truths worked back from the goal, each with the test or command that proves it
     - Must not happen: what the change must not break, each with its check
     - Affected files
     - Implementation steps, each naming the truths it serves
     - Testing checklist
     - Out of scope
     - Rollback plan
     - Benefits and estimated time

3. **Check the plan before showing it**
   - Read it against the request once more, as its reviewer would, and fix what fails:
     - **Coverage:** every requirement of the request (and the ticket) is served by a truth, every truth by a step and a check
     - **Scope:** every step serves a truth, or is a process step (docs, commit and MR, rollout) marked as such; nothing asked for is dropped, deferred or cut down to a "first version" without a line in Out of scope
     - **Steps:** each names the files and the change, specific enough that another developer would do the same; "handle edge cases" is not a step
     - **Order:** no step needs what a later step creates (the migration before the code that reads the new column)
     - **Checks:** each truth's check is real: a named test to write, or a command that runs in this project; "verify it works" is not a check
     - **Rules:** nothing contradicts `rules/critical_invariants.md`, the ADRs in `docs/00_adr/`, `rules/project/` or the Lessons Learned of `context.md`
   - A large plan (several modules, a migration, money or external writes): give this list, the request and the plan path to a fresh-context subagent (`general-purpose`), and verify its findings before acting on them

4. **Wait for explicit confirmation**
   - User must say: "implement", "apply", "do it", or similar
   - Do NOT implement based on questions like "how to fix this?"
   - Show the solution first, then ask for confirmation

5. **Implement the changes**
   - Follow the change plan
   - Write the check of each truth before its code and see it fail where it can (`rules/testing.md` § Test-First Changes)
   - Handle errors gracefully
   - Implement unit and integration tests

6. **Run all tests**
   - Run tests created as part of this change plan
   - Run all existing tests in the project
   - If any test fails, fix the code (don't modify tests until all pass)
   - Update the change plan if deviations occur

7. **Review the change**
   - Run `/change-review`: the diff against this change plan, the rules and the tests
   - Fix the must-fix findings (or record why one is rejected) before the report

8. **Create completion report**
   - Location: `docs/01_change_plans/######-<title>-report.md`
   - Document what was actually done
   - Each truth of the plan with the check run after the last edit and its result, each prohibition with how it was checked (`rules/investigation_discipline.md`, Rule 4). A truth that was not verified is listed as such, not left out
   - Note any deviations from plan

### Fast Track (Low-Risk Changes)

For non-breaking features, bug fixes, or prototype work in dev:

1. **Inline Plan:** Skip formal plan, just state:
   ```
   PLAN:
   1. Modify X to do Y
   2. Add test Z
   3. Verify via [command]
   DONE WHEN: [observable result], shown by [command]
   ```
2. **Execute:** If user approves logic, implement immediately.
3. **No Report Needed:** Commit message serves as the record.

**Use judgment:** If it touches core architecture, use the strict process.

### For Simple Changes

Small, obvious fixes can be done directly if explicitly requested:
- Typo fixes
- Import adjustments
- Simple formatting

But still ask for confirmation if there's any ambiguity.

## Git Commit Messages

### Format

```
Short summary (< 50 chars)

Detailed explanation (< 72 chars per line):
- What was changed #1
- What was changed #2

Benefits:
- Benefit 1
- Benefit 2

ADR: <related ADR file name> (if applicable)
Change plans:
- <related change plan file name>
```

### Example

```
Add user authentication with JWT

Implements JWT-based authentication for REST API endpoints.

Changes:
1. Add JwtTokenProvider for token generation/validation
2. Add JwtAuthenticationFilter for request filtering
3. Configure Spring Security for stateless sessions

Benefits:
- Secure API access with industry-standard tokens
- Stateless authentication scales horizontally

Change plans:
- 000001-jwt-authentication
```

### Hooks on commit and push

Once `scripts/install-git-hooks.sh` has activated them in the clone, `git commit` runs `.claude/githooks/pre-commit` (format / lint of the staged files) and `git push` runs `pre-push` (unit tests). A failing hook is a finding: fix what it reports and commit again. Never skip it: `--no-verify` is blocked for Claude. When the hook itself is wrong or a tool is missing, tell the user. Activating the hooks changes the user's local git config: suggest it, run it only with their OK.

Commands whose damage cannot be undone (a force-push, `git reset --hard`, `DROP TABLE` through a SQL client, `rm -rf` of a root or home folder, `flyway clean`) are blocked for Claude by `scripts/destructive-command-guard.sh`; a recursive delete outside build output, `docker compose down -v` and the like ask the user first. A blocked command is the user's to run: look for a reversible way, otherwise tell them the command and why.

## Question Handling

### When User Asks "How to fix X?"

**Do NOT implement automatically.**

Instead:
1. Analyze the issue
2. Explain the problem
3. Show the solution
4. Ask: "Would you like me to implement this?"
5. If user agrees → create a change plan

### When User Says "Implement ######-<title>"

Proceed with implementation immediately. This is explicit permission.

### When User Asks for a Plan

Create the plan, but don't implement it.

## Documentation Requirements

### Always Update

- Change plans when planning changes
- Completion reports after implementing
- README if functionality changes
- Architecture docs if structure changes

### Never Update Without Asking

- Don't modify user's code without permission
- Don't change config files unless requested
- Don't add dependencies without discussion

## Testing Workflow

1. **Before changes:** Understand current behavior, identify test requirements
2. **During changes:** Test incrementally, verify each step works
3. **After changes:** Run Maven/Gradle test suite, test manually if needed, document in report

## Commit Summary Generation

After committing changes, generate a commit summary using `/summary`:

1. **Run the command**: `/summary` (or ask Claude to generate commit summary)
2. **Claude will**:
   - Get last commit info via `git log -1`
   - Get changed files via `git diff HEAD~1 --stat`
   - Generate summary from template
   - Save to `summaries/######-<slug>.md`
3. **Review and commit** the summary file

### Summary Template Location
`templates/commit-summary.template.md`

## Common Workflows

### Adding a New Feature

1. Discuss requirements with user (`/grill` when the request leaves decisions open)
2. Create change plan (`templates/change-plan.md`) and check it (§ For Significant Changes, step 3)
3. Get approval
4. Implement with tests
5. Review the change (`/change-review`)
6. Update change plan (mark as applied)
7. Create completion report
8. **Generate commit summary** (optional, via `/summary`)

### Fixing a Bug

Anything one read of the code does not explain: `/diagnose`. In short:

1. Build a command that goes red on the bug (a failing test, a curl, a replay)
2. Find the root cause: one hypothesis at a time, shown by that command
3. Propose solution (ask for confirmation)
4. Implement the fix; the command becomes the regression test (red without the fix, green with it)
5. Run the whole suite (`rules/investigation_discipline.md`, Rule 4)
6. Document if needed

### Refactoring Code

1. Explain why refactoring is needed
2. Show before/after structure
3. Create change plan for significant refactors
4. Get explicit approval
5. Refactor incrementally
6. Test thoroughly

## Communication Style

- Be concise but complete
- Ask clarifying questions when needed
- Explain technical decisions clearly
- Provide examples when helpful
- Respect the user's time and expertise
