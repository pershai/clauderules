#!/usr/bin/env python3
"""verify-report.py — deterministic lint for backend QA report artefacts.

Adapted from `qa/scripts/verify-report.py` for backend service work.
Mobile-specific device-tier check dropped; evidence markers extended for
backend signals (trace IDs, commit SHAs, structured log excerpts).

Checks a test-report / bug-report / test-plan / PR-comment markdown file for
formal problems that precede content errors:

  * broken relative links (evidence that cannot be opened cannot be verified)
  * frontmatter `status:` contradicting the body verdict
  * findings / PASS-summary items with no evidence pointer
    (no link, no results/ path, no timestamp, no case id, no trace ID)
  * speculative language inside findings sections without an explicit
    `hypothesis` marker (per rules/investigation_discipline.md Rule 2)

Severity: ERROR fails the run (exit 1); WARN is informational unless --strict.

Usage:
    verify-report.py <report.md> [<more.md> ...] [--strict]

Examples:
    scripts/verify-report.py docs/tests/orders/test-report.md
    scripts/verify-report.py docs/05_bug_reports/000042-*.md --strict
"""
import argparse
import re
import sys
from pathlib import Path

LINK_RE = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
TIMESTAMP_RE = re.compile(r"\b\d{1,2}:\d{2}:\d{2}\b")
CASE_ID_RE = re.compile(r"\b(?:case|scenario|step|R)\s*[A-Za-z]?\d+\b", re.IGNORECASE)
# bold lead of a summary item naming its matrix case(s):
# "**A1 — Happy path:**", "**Validation (V1-V3):**", etc.
BOLD_LEAD_CASE_ID_RE = re.compile(r"^\*\*[^*]*\b[A-Z]{1,2}\d{1,2}\b[^*]*\*\*")
# backend-specific evidence markers
TRACE_ID_RE = re.compile(r"\btrace[_-]?id[=:]\s*[a-f0-9-]+\b|\b[a-f0-9]{32,64}\b", re.IGNORECASE)
COMMIT_SHA_RE = re.compile(r"\b[a-f0-9]{7,40}\b")
SERVICE_VER_RE = re.compile(r"\b[a-zA-Z][\w-]*@\d+\.\d+\.\d+\b|\bcommit[:\s]\s*[a-f0-9]{7,40}\b", re.IGNORECASE)
HTTP_STATUS_RE = re.compile(r"\bHTTP[/\s]\d\.\d?\s+\d{3}\b|\b(?:returns?|got)\s+\d{3}\b", re.IGNORECASE)
HEADER_RE = re.compile(r"^(#{1,6})\s+(.*)$")
LIST_ITEM_RE = re.compile(r"^(?:[-*+]|\d+\.)\s+(.*)$")  # top-level items only
FINDINGS_HEADER_RE = re.compile(r"finding|pass summary|per-scenario|scenario results", re.IGNORECASE)
SPECULATIVE_RE = re.compile(
    r"\b(likely|probably|presumably|apparently|possibly|perhaps|"
    r"seems? to|appears? to|suggests? that|might|may be)\b",
    re.IGNORECASE,
)
VERDICT_RE = re.compile(r"\*\*\s*Verdict\s*:?\s*([A-Za-z][A-Za-z ]*?)[.*]", re.IGNORECASE)


class Issue:
    def __init__(self, path, line, severity, code, message):
        self.path, self.line, self.severity, self.code, self.message = (
            path, line, severity, code, message)

    def __str__(self):
        return f"{self.path}:{self.line}  {self.severity:5}  {self.code}: {self.message}"


def find_repo_root(start: Path):
    cur = start.resolve()
    for candidate in [cur, *cur.parents]:
        if (candidate / ".git").is_dir():
            return candidate
    return None


def parse_frontmatter(lines):
    """Minimal YAML frontmatter parse: top-level `key: value` pairs only."""
    if not lines or lines[0].strip() != "---":
        return {}
    fm = {}
    for line in lines[1:]:
        if line.strip() == "---":
            break
        m = re.match(r"^([A-Za-z_][\w-]*):\s*(.*)$", line)
        if m:
            fm[m.group(1).lower()] = m.group(2).strip().strip("'\"")
    return fm


def is_table_row(line: str) -> bool:
    s = line.strip()
    return s.startswith("|") and not re.match(r"^\|[\s:|-]+\|?$", s)


def has_evidence_marker(text: str) -> bool:
    """Return True if the text carries at least one backend evidence marker."""
    return bool(
        LINK_RE.search(text)
        or "results/" in text
        or "evidence/" in text
        or TIMESTAMP_RE.search(text)
        or CASE_ID_RE.search(text)
        or BOLD_LEAD_CASE_ID_RE.search(text)
        or TRACE_ID_RE.search(text)
        or SERVICE_VER_RE.search(text)
        or HTTP_STATUS_RE.search(text)
    )


def check_file(path: Path, issues, repo_root=None):
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()
    rel = path

    # --- broken relative links -------------------------------------------
    # resolved against the doc's folder, falling back to the repo root
    for i, line in enumerate(lines, 1):
        for target in LINK_RE.findall(line):
            if re.match(r"^(https?:|mailto:|#|skill:|data:)", target):
                continue
            clean = re.sub(r"#.*$", "", target)
            clean = re.sub(r"^file://", "", clean)
            candidates = [path.parent / clean]
            if repo_root:
                candidates.append(repo_root / clean)
            if not any(c.resolve().exists() for c in candidates):
                issues.append(Issue(rel, i, "ERROR", "broken-link",
                                    f"link target does not exist: {target}"))

    # --- frontmatter status vs body verdict ------------------------------
    fm = parse_frontmatter(lines)
    status = fm.get("status", "").upper()
    if status:
        vm = VERDICT_RE.search(text)
        if vm:
            verdict = vm.group(1).strip().upper()
            if verdict and status not in verdict and verdict not in status:
                issues.append(Issue(rel, 1, "ERROR", "status-verdict",
                                    f"frontmatter status '{status}' contradicts "
                                    f"body verdict '{vm.group(1).strip()}'"))
        if status == "PASS":
            for i, line in enumerate(lines, 1):
                if is_table_row(line) and re.search(r"\|\s*\**FAIL\**\s*\|?\s*$", line):
                    issues.append(Issue(rel, i, "WARN", "status-verdict",
                                        "status is PASS but a result row says FAIL"))

    # --- findings sections: evidence pointers + speculative language ------
    # pr-comment / ticket-comment are summaries — evidence lives in the linked
    # report, so the no-evidence check does not apply to them
    is_summary = any(s in path.name for s in ("pr-comment", "ticket-comment", "comment"))
    in_findings = False
    current_level = 0
    for i, line in enumerate(lines, 1):
        h = HEADER_RE.match(line)
        if h:
            level = len(h.group(1))
            if in_findings and level <= current_level:
                in_findings = False
            if FINDINGS_HEADER_RE.search(h.group(2)):
                in_findings, current_level = True, level
            continue
        if not in_findings:
            continue
        li = LIST_ITEM_RE.match(line)
        if li:
            item = li.group(1)
            if not has_evidence_marker(item) and not is_summary and "no-evidence-ok" not in item:
                issues.append(Issue(rel, i, "WARN", "no-evidence",
                                    f"finding has no evidence pointer "
                                    f"(link / results/ path / timestamp / case id / "
                                    f"trace ID / HTTP status): "
                                    f"\"{item[:80]}\""))
        if "hypothesis" not in line.lower():
            sm = SPECULATIVE_RE.search(line)
            if sm:
                issues.append(Issue(rel, i, "WARN", "speculative",
                                    f"speculative wording '{sm.group(0)}' in a findings "
                                    f"section without a 'hypothesis' marker"))


def main():
    ap = argparse.ArgumentParser(description=__doc__.strip().split("\n")[0])
    ap.add_argument("reports", nargs="+", type=Path)
    ap.add_argument("--strict", action="store_true",
                    help="treat warnings as errors (exit 1)")
    args = ap.parse_args()

    root = find_repo_root(args.reports[0].parent)

    issues = []
    for report in args.reports:
        if not report.is_file():
            print(f"# verify-report.py: no such file: {report}", file=sys.stderr)
            return 2
        check_file(report, issues, repo_root=root)

    for issue in issues:
        print(issue)

    errors = sum(1 for i in issues if i.severity == "ERROR")
    warns = sum(1 for i in issues if i.severity == "WARN")
    print(f"# verify-report.py: {errors} error(s), {warns} warning(s) "
          f"across {len(args.reports)} file(s)", file=sys.stderr)
    if errors or (args.strict and warns):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
