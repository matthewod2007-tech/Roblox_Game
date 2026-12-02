# Pixel Drag Racer — Agent Instructions

@[Vault Index](index.md)

## Workspace Rules
1. **Obsidian-First Context (Low Token Usage):** Only `index.md` is auto-loaded above. Read individual Obsidian vault notes (`CONTEXT_MEMORY.md`, `01`–`06`) **on demand** for the task at hand. Avoid reading bulky archives (`PROJECT_STATUS.md`, `IMPLEMENTATION_PLAN.md`, `WHAT_WE_BUILT.txt`) unless explicitly needed.
2. **Rebuild After Script Edits:** Whenever you modify any `.luau` file in `src/`, rebuild `PixelDragRacer.rbxlx` by running:
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\build_rbxlx.ps1
   ```
   (Use `.\scripts\verify.ps1` for build + verification.)
3. **Keep the Vault Current:** After meaningful code changes, new features, or bug fixes, update the relevant concise Obsidian note (`CONTEXT_MEMORY.md` / `01`–`06`) so future sessions don't need to re-read source files. Update `PROJECT_STATUS.md` only for major milestones.
