return {
  'NeogitOrg/neogit',
  lazy = true,
  cmd = 'Neogit',
  -- No extra dependencies: Neogit ships its own async; the built-in
  -- diff viewer is used (diffview is optional), snacks for selection.
  dependencies = { 'folke/snacks.nvim' },
  opts = {
    integrations = { snacks = true },
  },
  keys = {
    { '<leader>gg', '<cmd>Neogit<cr>', desc = 'Neogit status' },
  },
}
