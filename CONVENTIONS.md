# Code conventions

One rule does most of the work here, so it gets its own file.

## No comments in Swift source

`Meeter/` and `MeeterTests/` contain **zero comments** — no `//`, no `/* */`, no doc comments, no `// MARK:`. This is deliberate and currently 100% upheld. Keep it that way.

The code is meant to read top-to-bottom in plain English through **names**, not annotations. If you feel the urge to write a comment, treat that urge as a signal to rename or restructure — not to type the comment.

### Why

- **Comments drift.** Code changes, the comment doesn't, and now it lies. A wrong *name* is obvious and the compiler often catches it; a wrong *comment* is invisible until it misleads someone.
- **The architecture already explains itself.** Pure engines isolate the tricky logic, planners bridge them to data, and one `EditorRoute` enum lists every screen. Intent lives in structure and types, which the compiler keeps honest.
- **It forces better design.** Self-documenting code pushes you toward clearer names, smaller functions, and stronger types — the comment was usually hiding a design that wanted to be split up.

### What to do instead

| Instead of a comment… | Do this |
|---|---|
| `// projected grade if this task is aced` | name it: `projectedIfAced`, `payoffPercent` |
| `// step 1: … / step 2: …` | extract each step into a well-named `private func` or computed property |
| `// can be nil when there's no data` | make it `Optional` and let the type say so |
| `// "A" or "B" day` | model it (`enum` / `DayTypeResolution`), never a bare `String` + a note |
| *why* a whole feature exists | put it in `PLAN.md` / `V1_SPEC.md` / `CLAUDE.md`, not the source |

Prose that explains a **decision** or the **product** belongs in the markdown docs, where it can be read, reviewed, and updated without touching code. The source stays prose-free.

### Scope and the one exception

- **App + test code (`Meeter/`, `MeeterTests/`): comment-free, always.**
- `scripts/export_icon.swift` is a standalone, hand-run dev tool *outside* the app and test targets. It carries a short usage header (how to compile and run it) because that's the only place those instructions can live. This is the **sole** exception — do not generalize it back into the app.
- The `/* … */` markers in `Meeter.xcodeproj/project.pbxproj` are Xcode's own section labels, not authored comments — leave them.

### Verify

From the repo root, both of these must print nothing:

```
grep -rn "//" Meeter/ MeeterTests/ --include="*.swift" | grep -v "https://\|http://\|mailto:"
grep -rn "/\*" Meeter/ MeeterTests/ --include="*.swift"
```

If a line prints, that line is the bug. Rename or restructure until the comment is unnecessary, then delete it.
