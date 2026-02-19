# Changelog

All notable changes to Claude Standards will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Git subtree setup script (`setup-claude.sh`)
- `context.template.md` for project initialization
- `/deploy` skill for Docker deployment
- `/frontend` skill for React/Vite/PrimeReact development
- Document numbering automation (`scripts/next-doc-number.sh`)
- Team onboarding presentation in `docs/`

### Changed
- Restructured for git subtree distribution (instead of submodule)
- `context.md` → `context.template.md` (template for projects)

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

### Upgrading from manual copy to subtree

If your project previously copied `.claude/` files manually:

```bash
# Backup your context.md
cp .claude/context.md ./context.md.backup

# Remove old .claude
rm -rf .claude
git add -A && git commit -m "Remove old .claude for subtree migration"

# Add via subtree
git subtree add --prefix=.claude <repo> main --squash

# Restore your context.md
mv ./context.md.backup .claude/context.md
rm .claude/context.template.md
git add .claude/ && git commit -m "Restore project context.md"
```
