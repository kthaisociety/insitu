local mark = require("insitu.selection.mark")
local prompt = require("insitu.prompt")

local M = {}

---Where the prompt comes from: the file, the cursor and the selection, which
---is the current line when nothing was selected
---@param sel insitu.Selection
---@param with_text? boolean also send the selected text, for a prompt that is
---not the selection itself
---@return string
function M.location(sel, with_text)
	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	local lines = {
		"file: " .. vim.api.nvim_buf_get_name(sel.buffer),
		("cursor: %d:%d"):format(row, col),
	}
	local pos = mark.get(sel)
	if pos then
		local first, last = pos[1] + 1, pos[3].end_row + 1
		lines[#lines + 1] = first == last
				and ("selection: line %d"):format(first)
			or ("selection: lines %d-%d"):format(first, last)
	end
	return prompt.coalesce({
		prompt.clause("context", table.concat(lines, "\n")),
		with_text and prompt.clause("selection", sel.text) or nil,
	})
end

return M
