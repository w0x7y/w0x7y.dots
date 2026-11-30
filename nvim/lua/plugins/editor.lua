return {
  -- Flash
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    opts = {
      modes = { char = { jump_labels = true } },
    },

    keys = {
      {
        "S",
        mode = { "n", "x", "o" },
        function()
          require("flash").jump({
            search = {
              mode = "search",
              max_length = 20,
            },
            label = {
              uppercase = true,
            },
          })
        end,
        desc = "Flash",
      },
    },
  },

  -- Git signs, and the cursor line's blame after it. <leader>tb toggles the blame and
  -- saves the choice, so it holds across sessions: on until turned off, as in vis
  {
    "lewis6991/gitsigns.nvim",
    opts = function()
      local f = io.open(vim.fn.stdpath("state") .. "/blame")
      local off = f and f:read("l") == "off"
      if f then
        f:close()
      end
      return { current_line_blame = not off }
    end,
    config = function(_, opts)
      local gitsigns = require("gitsigns")
      gitsigns.setup(opts)
      vim.keymap.set("n", "<leader>tb", function()
        local on = gitsigns.toggle_current_line_blame()
        vim.fn.writefile({ on and "on" or "off" }, vim.fn.stdpath("state") .. "/blame")
        vim.notify("blame " .. (on and "on" or "off"))
      end, { desc = "Toggle the git blame, remembered across sessions" })
    end,
  },

  -- Auto pairs
  {
    "windwp/nvim-autopairs",
    event = "InsertEnter",
    opts = {},
  },

  -- Auto close + auto rename HTML tags
  {
    "windwp/nvim-ts-autotag",
    event = { "BufReadPre", "BufNewFile" },
    opts = {
      opts = { enable_close_on_slash = true }, -- typing </ also closes the open tag
    },
  },
}
