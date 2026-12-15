local config = require("insitu.config")

local M = {}

-- the widest a float gets, so a caller can lay its lines out to fit
M.MAX_WIDTH = 80

---@class insitu.float.Opts
---@field title? string what the popup shows, in its border
---@field footer? string what it concerns, in its border

---True when the popup has a border, whether the config asked for it or the
---'winborder' option did. A title and footer need one to sit in: without it
---they have nowhere to go, so they are left off
---@return boolean
function M.framed()
	local border = config.get().popup_border
	if border == nil then
		-- unset, the window takes the border 'winborder' gives it
		border = vim.o.winborder
	end
	return border ~= "none" and border ~= ""
end

---Shows lines as markdown, row for row, so callers can decorate them
---@param lines string[]
---@param focus_id string
---@param wrap boolean? let the window wrap long lines, true by default. With
---false the lines are the buffer's own, so j and k step through them
---@param opts? insitu.float.Opts the border's text, shown only with a border
---@return integer? buf
---@return integer? win
function M.open(lines, focus_id, wrap, opts)
	-- floating window with no text errors due to 0 width
	if vim.trim(table.concat(lines, "")) == "" then
		return
	end

	opts = opts or {}
	local framed = M.framed()

	-- no syntax, the markdown syntax path drops blank lines and shifts rows
	local buf, win = vim.lsp.util.open_floating_preview(lines, nil, {
		max_width = M.MAX_WIDTH,
		max_height = math.floor(vim.o.lines * 0.6),
		focusable = true,
		focus_id = focus_id, -- press the mapping again to jump inside
		wrap = wrap ~= false,
		-- unset, the window follows the 'winborder' option
		border = config.get().popup_border,
		title = framed and opts.title or nil,
		title_pos = framed and opts.title and "center" or nil,
	})
	-- open_floating_preview carries the title over, the footer is set here
	if framed and opts.footer then
		pcall(vim.api.nvim_win_set_config, win, {
			footer = opts.footer,
			footer_pos = "center",
		})
	end
	vim.bo[buf].filetype = "markdown"
	vim.treesitter.start(buf)
	vim.wo[win].conceallevel = 2
	return buf, win
end

return M
