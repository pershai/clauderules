# Development Workflow

## Core Principle

**Never make changes to files without explicit confirmation or request to implement.**

## Document Numbering (Auto)

All files in `docs/` subfolders **must** use the `######-<title>.md` pattern:

| Folder | Purpose |
|--------|---------|
| `00_adr/` | Architecture Decision Records |
| `01_change_plans/` | Change plans and completion reports |
| `02_implementation_logs/` | Implementation logs and notes |
| `03_testing_guides/` | Testing documentation and guides |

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
   - Location: `docs/01_change_plans/######-<short-descriptive-title>.md`
   - Include:
     - Background and issue description
     - Affected files
     - Implementation steps
     - Testing checklist
     - Rollback plan
     - Benefits and estimated time

3. **Wait for explicit confirmation**
   - User must say: "implement", "apply", "do it", or similar
   - Do NOT implement based on questions like "how to fix this?"
   - Show the solution first, then ask for confirmation

4. **Implement the changes**
   - Follow the change plan
   - Test as you go
   - Handle errors gracefully
   - Implement unit and integration tests

5. **Run all tests**
   - Run tests created as part of this change plan
   - Run all existing tests in the project
   - If any test fails, fix the code (don't modify tests until all pass)
   - Update the change plan if deviations occur

6. **Create completion report**
   - Location: `docs/01_change_plans/######-<title>-report.md`
   - Document what was actually done
   - List verification steps and tests
   - Note any deviations from plan

### Fast Track (Low-Risk Changes)

For non-breaking features, bug fixes, or prototype work in dev:

1. **Inline Plan:** Skip formal plan, just state:
   ```
   PLAN:
   1. Modify X to do Y
   2. Add test Z
   3. Verify via [command]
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

1. Discuss requirements with user
2. Create change plan
3. Get approval
4. Implement with tests
5. Update change plan (mark as applied)
6. Create completion report
7. **Generate commit summary** (optional, via `/summary`)

### Fixing a Bug

1. Reproduce the issue
2. Identify root cause
3. Propose solution (ask for confirmation)
4. Implement fix
5. Verify fix works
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
