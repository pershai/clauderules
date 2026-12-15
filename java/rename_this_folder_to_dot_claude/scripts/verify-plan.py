#!/usr/bin/env python3
"""verify-plan.py — deterministic coverage lint for backend test plans.

Adapted from `qa/scripts/verify-plan.py` for backend service work.
Mobile-specific device / platform-checklist arguments dropped.

Companion to verify-report.py, applied BEFORE execution (rules: qa_best_practices
§12 traceability, §13 dimensions, §5 measurable criteria, §11 out-of-scope).

Checks a test-plan markdown file against its feature-spec:

  * requirements traceability, both directions (§12): every R-id in the
    feature-spec has >=1 matrix case or an Out-of-scope mention; every matrix
    case names an R-id (or `regression` / `exploratory`); unknown R-ids flagged
  * Coverage dimensions table present, every row decided (§13)
  * Out of scope section present (§11 — residual-risk communication)
  * vague pass/fail wording ("works correctly", "as expected", ...) (§5)

Severity: ERROR fails the run (exit 1); WARN is informational unless --strict.
`plan-lint-ok` on a line suppresses WARNs for that line.

Usage:
    verify-plan.py <test-plan.md> [--spec feature-spec.md] [--strict]

feature-spec.md is auto-detected next to the plan when --spec is omitted.
"""
import argparse
import re
import sys
from pathlib import Path

HEADER_RE = re.compile(r"^(#{1,6})\s+(.*)$")
RID_RE = re.compile(r"\bR(\d+)\b")
MATRIX_HEADER_RE = re.compile(r"test matrix", re.IGNORECASE)
DIMENSIONS_HEADER_RE = re.compile(r"(coverage )?dimensions", re.IGNORECASE)
OUT_OF_SCOPE_HEADER_RE = re.compile(r"out of scope", re.IGNORECASE)
CRITERIA_HEADER_RE = re.compile(r"pass/?fail|criteria", re.IGNORECASE)
VAGUE_RE = re.compile(
    r"\bworks?\s+(correctly|fine|as expected)\b|\bas expected\b|"
    r"\blooks?\s+(fine|good|ok)\b|\bbehaves?\s+correctly\b|"
    r"\bcorrect(ly)?\s+displayed\b|\bdisplayed\s+correctly\b|"
    r"\bfunction(s|ing)?\s+(properly|correctly)\b",
    re.IGNORECASE,
)
NON_REQ_LABELS = {"regression", "exploratory"}


class Issue:
    def __init__(self, path, line, severity, code, message):
        self.path, self.line, self.severity, self.code, self.message = (
            path, line, severity, code, message)

    def __str__(self):
        return f"{self.path}:{self.line}  {self.severity:5}  {self.code}: {self.message}"


def is_table_row(line: str) -> bool:
    s = line.strip()
    return s.startswith("|") and not re.match(r"^\|[\s:|-]+\|?$", s)


def cells(line: str):
    return [c.strip() for c in line.strip().strip("|").split("|")]


def sections(lines):
    """Yield (header_text, level, start_line, end_line) for every header;
    end_line = line before the next header of same-or-higher level."""
    heads = [(i, len(m.group(1)), m.group(2))
             for i, ln in enumerate(lines, 1) if (m := HEADER_RE.match(ln))]
    for idx, (start, level, text) in enumerate(heads):
        end = len(lines)
        for nstart, nlevel, _ in heads[idx + 1:]:
            if nlevel <= level:
                end = nstart - 1
                break
        yield text, level, start, end


def section_lines(lines, header_re):
    """Concatenated (line_no, text) of every section whose header matches."""
    out = []
    for text, _, start, end in sections(lines):
        if header_re.search(text):
            out.extend((i, lines[i - 1]) for i in range(start + 1, end + 1))
    return out


def tables_in(sect):
    """Group section lines into tables: list of [(line_no, cells), ...],
    first row of each is the header row. Separator rows (|---|) stay inside
    their table — they must not split header from body."""
    tables, cur = [], []
    for no, ln in sect:
        if is_table_row(ln):
            cur.append((no, cells(ln)))
        elif ln.strip().startswith("|"):
            continue                      # separator row — keep the table open
        elif cur:
            tables.append(cur)
            cur = []
    if cur:
        tables.append(cur)
    return tables


def spec_requirements(spec_path: Path):
    """R-ids declared in the feature-spec's Requirements section."""
    lines = spec_path.read_text(encoding="utf-8").splitlines()
    req_lines = section_lines(lines, re.compile(r"^requirements$", re.IGNORECASE))
    rids = []
    for _, ln in req_lines:
        for m in RID_RE.finditer(ln):
            rid = f"R{m.group(1)}"
            if rid not in rids:
                rids.append(rid)
    return rids


def check_plan(path: Path, spec_path, issues):
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()

    def add(line, sev, code, msg):
        if sev == "WARN" and line and 0 < line <= len(lines) and "plan-lint-ok" in lines[line - 1]:
            return
        issues.append(Issue(path, line, sev, code, msg))

    # --- out-of-scope section (needed by traceability too) -----------------
    oos = section_lines(lines, OUT_OF_SCOPE_HEADER_RE)
    oos_text = "\n".join(ln for _, ln in oos)
    if not oos:
        add(1, "ERROR", "no-out-of-scope",
            "no 'Out of scope' section — residual risk must be communicated "
            "explicitly (rules/qa_best_practices.md §11)")

    # --- requirements traceability (§12) ------------------------------------
    rids = spec_requirements(spec_path) if spec_path else []
    if spec_path and not rids:
        add(1, "WARN", "no-rids",
            f"feature-spec {spec_path.name} declares no R-ids — traceability "
            f"check skipped (number requirements R1..Rn per §12)")

    matrix = section_lines(lines, MATRIX_HEADER_RE)
    matrix_tables = tables_in(matrix)
    covered = set()
    if not matrix_tables:
        add(1, "ERROR", "no-matrix", "no table found under a 'Test matrix' section")
    for table in matrix_tables:
        head_no, head = table[0]
        cols = [c.lower() for c in head]
        try:
            req_col = cols.index("req")
        except ValueError:
            if rids:
                add(head_no, "ERROR", "no-req-column",
                    "matrix table has no 'Req' column — cases must map to "
                    "feature-spec R-ids (§12)")
            continue
        for no, row in table[1:]:
            if len(row) <= req_col:
                continue
            cell = row[req_col]
            cell_rids = RID_RE.findall(cell)
            labels = {w.lower() for w in re.findall(r"[A-Za-z]+", cell)}
            if not cell_rids and not (labels & NON_REQ_LABELS):
                add(no, "ERROR", "case-unmapped",
                    f"case '{row[0]}' has no R-id (or regression/exploratory "
                    f"label) in its Req cell (§12)")
            for n in cell_rids:
                rid = f"R{n}"
                covered.add(rid)
                if rids and rid not in rids:
                    add(no, "ERROR", "unknown-req",
                        f"case '{row[0]}' references {rid}, not declared in "
                        f"the feature-spec (has: {', '.join(rids)})")
    for rid in rids:
        if rid in covered:
            continue
        if re.search(rf"\b{rid}\b", oos_text):
            continue
        add(1, "ERROR", "req-uncovered",
            f"{rid} has no matrix case and no Out-of-scope mention (§12)")

    # --- coverage dimensions (§13) ------------------------------------------
    dim_sect = section_lines(lines, DIMENSIONS_HEADER_RE)
    dim_tables = tables_in(dim_sect)
    if not dim_tables:
        add(1, "ERROR", "no-dimensions",
            "no 'Coverage dimensions' table — every dimension needs an "
            "explicit decision: covered / not applicable / excluded (§13)")
    for table in dim_tables:
        for no, row in table[1:]:
            if not row or not row[0]:
                continue
            decision = row[1] if len(row) > 1 else ""
            if not decision:
                add(no, "ERROR", "dimension-undecided",
                    f"dimension '{row[0][:60]}' has an empty decision — "
                    f"silence is the only wrong answer (§13)")

    # --- vague pass/fail wording (§5) ----------------------------------------
    for no, ln in section_lines(lines, CRITERIA_HEADER_RE):
        m = VAGUE_RE.search(ln)
        if m and not ln.strip().startswith("<"):   # skip template guidance
            add(no, "WARN", "vague-criterion",
                f"'{m.group(0)}' is not a measurable criterion — name the "
                f"log line / HTTP status / DB row / metric value (§5)")


def main():
    ap = argparse.ArgumentParser(description=__doc__.strip().split("\n")[0])
    ap.add_argument("plan", type=Path)
    ap.add_argument("--spec", type=Path,
                    help="feature-spec (default: feature-spec.md next to the plan)")
    ap.add_argument("--strict", action="store_true",
                    help="treat warnings as errors (exit 1)")
    args = ap.parse_args()

    if not args.plan.is_file():
        print(f"# verify-plan.py: no such file: {args.plan}", file=sys.stderr)
        return 2
    spec_path = args.spec
    if spec_path is None:
        cand = args.plan.parent / "feature-spec.md"
        spec_path = cand if cand.is_file() else None
    if spec_path is not None and not spec_path.is_file():
        print(f"# verify-plan.py: no such spec: {spec_path}", file=sys.stderr)
        return 2

    issues = []
    if spec_path is None:
        issues.append(Issue(args.plan, 1, "WARN", "no-spec",
                            "no feature-spec found next to the plan — "
                            "traceability check skipped (workflow step 0)"))
    check_plan(args.plan, spec_path, issues)

    for issue in issues:
        print(issue)
    errors = sum(1 for i in issues if i.severity == "ERROR")
    warns = sum(1 for i in issues if i.severity == "WARN")
    print(f"# verify-plan.py: {errors} error(s), {warns} warning(s)",
          file=sys.stderr)
    return 1 if errors or (args.strict and warns) else 0


if __name__ == "__main__":
    sys.exit(main())
