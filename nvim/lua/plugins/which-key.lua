return {
  'folke/which-key.nvim',
  event = 'VeryLazy',
  opts = {
    preset = 'modern',
    -- Descriptions for the leader groups (shown when you press <leader>).
    spec = {
      { '<leader>f', group = 'find' },
      { '<leader>g', group = 'git' },
      { '<leader>h', group = 'hunks' },
    },
  },
}
