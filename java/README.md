# Claude Rules for Java/Spring Boot Projects

Standardized Claude Code configuration for Java/Spring Boot projects.

## Quick Start

### Linux/macOS

```bash
# Clone this repo (once)
git clone https://github.com/your-org/claude-rules-java.git

# Run setup script
cd claude-rules-java
./setup.sh /path/to/your-project
```

### Windows (PowerShell)

```powershell
# Clone this repo (once)
git clone https://github.com/your-org/claude-rules-java.git

# Run setup script
cd claude-rules-java
.\setup.ps1 -TargetProject "C:\path\to\your-project"
```

### What the script does

1. Copies `rename_this_folder_to_dot_claude/` to your project as `.claude/`
2. Creates `context.md` from template
3. Preserves your existing `context.md` if updating

## What's Included

| Component | Description |
|-----------|-------------|
| **Skills** | Role-based personas (`/backend`, `/qa`, `/devops`, `/security`, `/api-design`, `/frontend`, `/deploy`) |
| **Rules** | Architecture, design patterns, testing, Maven, Docker standards |
| **Workflows** | Change plans, assumption surfacing, push-back patterns |
| **Scripts** | Helper tools for document numbering |

## After Setup

1. Edit `.claude/context.md` with your project's current state
2. Start Claude Code in your project directory
3. Claude will auto-detect context and apply appropriate skills

## Updating

To get the latest rules:

```bash
cd claude-rules-java
git pull

# Re-run setup (your context.md is preserved automatically)
./setup.sh /path/to/your-project
```

## Documentation

See [rename_this_folder_to_dot_claude/README.md](rename_this_folder_to_dot_claude/README.md) for detailed documentation.

## License

MIT
