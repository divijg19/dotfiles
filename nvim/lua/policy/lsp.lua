-- LSP servers managed outside Mason.
-- These attach from PATH rather than through mason-lspconfig.
-- Everything not listed here remains managed by mason-lspconfig.

local M = {}

M.external_servers = {
  gopls = { mason = false },
  clangd = { mason = false },
  -- Owned by rustup and wired through rustaceanvim.
  rust_analyzer = { mason = false },
}

M.excluded_servers = {
  -- Extras that are not enabled; keep these out if they ever are.
  marksman = true,
  dockerls = true,
  docker_compose_language_service = true,
}

return M
