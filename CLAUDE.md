# SnowTrain: notes for Claude

- Read [CODEMAP.md](CODEMAP.md) first to find the right files, then open only the scripts you need.
- Any PR that adds, moves, renames or repurposes a script must update CODEMAP.md in the same PR.
- Never change `config/version` in `project.godot` (the title screen shows it): Jyve sets it by hand. PRs changing it kept causing merge conflicts.
