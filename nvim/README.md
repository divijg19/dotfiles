# nvim

LazyVim-based Neovim config, tuned for C, C++, Lua, Go and Rust.

## Layout

| Path | Role |
|---|---|
| `init.lua` | Bootstraps `config.lazy`. |
| `lua/config/` | Options, autocmds, keymaps, project runner, language adapters. |
| `lua/plugins/` | LazyVim plugin overrides and additions. |
| `lua/policy/` | Tool ownership policy (see `lua/policy/README.md`). |
| `lua/util/` | Execution helpers. |
| `KEYMAPS.md` | The documented keymap surface. |
| `lazyvim.json` | Enabled LazyVim extras. |
| `lazy-lock.json` | Pinned plugin revisions. |

## Keymaps

See [KEYMAPS.md](KEYMAPS.md). The rule is: `c` belongs to the LSP, custom keys
only use free slots there; project-level actions live under `r`.

## Checks

There is no Neovim runtime in CI, so the config is checked statically:

```sh
stylua --check nvim
find nvim -name '*.lua' -print0 | xargs -0 -n1 luac -p
nvim --headless -u NONE --cmd 'set rtp+=nvim' +'lua require("config.keymaps")' +qa
nvim --headless -u NONE --cmd 'set rtp+=nvim' +'lua dofile("nvim/tests/headless.lua")' +qa!
```

## Upgrading Neovim

`lazy-lock.json` is pinned. Upgrade only after LazyVim supports the new
release, then run `:Lazy update`, `:checkhealth`, review `:messages` for
deprecations, and re-run the checks above.

Announced breaking changes for 0.13 and our exposure:

| Change | Exposure |
|---|---|
| `Q`/`gQ` remapped | No custom mappings. |
| `BufModifiedSet` removed | Not used. |
| `vim.opt` chaining changed | We use `:append`, not chaining. |
| `nvim_win_set_height/width` deprecated | Not used; prefer `vim.api.nvim_win_resize`. |
| LSP `attached_buffers` format changed | Not used in our code. |
| `vim.F` deprecated (`vim.nonnil`), removed in 0.15 | Not used. |
| `client.notify` deprecated | Not used; prefer `client:notify`. |
| Command-line window redesigned | No custom cmdwin code. |
| `nvim -es` behavior changed | No scripts rely on it. |
| Diagnostic `current_line` tied to CursorHold | `updatetime` is 200 via LazyVim. |

The remaining risk surface is plugins, not our Lua: blink, snacks, neotest,
rustaceanvim and LazyVim itself.
