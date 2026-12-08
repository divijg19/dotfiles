# Keymaps

`<leader>` is Space. The `c` prefix is owned by the LSP: custom keys only take
free slots there, and no LSP default is disabled.

## Language actions

Defined in `lua/config/keymaps.lua`; adapters in `lua/config/languages.lua`;
execution in `lua/util/runner.lua`.

| Key | Action | Behavior |
|---|---|---|
| `<leader>cx` | Run | Compile (if needed) and run in a terminal split |
| `<leader>cb` | Build | Make/CMake project build when available, else single file |
| `<leader>ct` | Test (Project) | Go (`go test ./...`) and Rust (`cargo test`) from the project root |
| `<leader>cD` | Debug | `gdb`/`lldb`, `rust-gdb`, or `dlv` in a terminal split |
| `<leader>cX` | Stop | Kills the running job or terminal |
| `<leader>cO` | Recall Output | Reopen the last async job output |
| `<leader>cL` | Lint | `golangci-lint` stays explicit for Go |
| `<leader>cd` | Line Diagnostics | LazyVim default, kept for discoverability |

Supported filetypes: C (`gcc`), C++ (`g++`), Go, Lua, Rust, POSIX sh,
Bash and Fish scripts; Objective-C/C++ reuse the C/C++ adapters when `clang`
is installed. Build and test run from the project root; run and debug use the
file's directory.

## LSP keys under `c`

These remain LazyVim's and are never overridden:

| Key | Action |
|---|---|
| `<leader>ca` | Code action |
| `<leader>cr` | Rename symbol |
| `<leader>co` | Organize imports |
| `<leader>cR` | Rename file |
| `<leader>cA` | Source action |
| `<leader>cl` | LSP config |
| `<leader>cf` | Format |
| `<leader>cc` / `<leader>cC` | Code lens run / refresh (server codelens disabled) |

## Terminal

| Key | Action |
|---|---|
| `<C-/>` | Toggle the singleton main terminal (current file's directory) |
| `<C-`>` | Open Ghostty or Foot in the current file's directory |
| `q` / `<Esc>` | Close a runner terminal split (terminal mode) |

At most one runner job or terminal is active. Starting another asks before
stopping the running one; `<leader>cX` stops it without asking.

## Tests (neotest)

Provided by `test.core`:

`<leader>tt` file, `<leader>tr` nearest, `<leader>tT` all, `<leader>tl` last,
`<leader>ts` summary, `<leader>to` output, `<leader>tO` output panel,
`<leader>tS` stop.

`<leader>ct` is the project-level counterpart: it runs the language's own
command (Go/Rust) rather than the neotest UI.

## Project run

`<leader>r` runs the best target for the project: Love2D (`main.lua`),
`cargo run`, `go run .`, `make run`, or a CMake-built executable. With no
target it opens a menu: run last, select target, or enter a custom command.
No `rl`/`rs`/`rc` mappings are bound, so `r` stays immediate.
Project runs use a persistent, toggleable Snacks terminal at the project root.

## Discovery

`:map <leader>c`, the which-key popup on Space, or LazyVim's keymap picker
`:map <leader>c`, the which-key popup on Space, or any picker keymap
search.
