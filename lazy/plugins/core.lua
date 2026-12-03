-- every spec file under the "plugins" directory will be loaded automatically by lazy.nvim
--
-- In your plugin files, you can:
-- * add extra plugins
-- * disable/enabled LazyVim plugins
-- * override the configuration of LazyVim plugins
return {
	-- {
	--   "catppuccin/nvim",
	--   lazy = true,
	--   name = "catppuccin",
	--   opts = {
	--     transparent_background = true,
	--     flavour = "frappe",
	--   },
	-- },
	{
		"folke/tokyonight.nvim",
		opts = {
			transparent = true,
		},
	},
	{
		"stevearc/aerial.nvim",
		opts = {
			backends = {
				default = { "treesitter", "lsp" },
				markdown = { "markdown" },
			},
		},
	},
	-- {
	-- 	"LazyVim/LazyVim",
	-- 	opts = {
	-- 		-- colorscheme = "catppuccin",
	-- 		colorscheme = "tokyonight",
	-- 	},
	-- },
	-- {
	-- 	"nvim-lualine/lualine.nvim",
	-- 	dependencies = {
	-- 		"nvim-lua/lsp-status.nvim",
	-- 	},
	-- 	opts = {
	-- 		sections = {
	-- 			lualine_z = {
	-- 				function()
	-- 					return require("lsp-status").status()
	-- 				end,
	-- 			},
	-- 		},
	-- 	},
	-- },
}
