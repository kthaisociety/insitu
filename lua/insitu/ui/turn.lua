---How a float shows the user's own turn, so the detail and the history show it
---the same way
local M = {}

-- names the instructions, where a selection is named by its location
M.INSTRUCTION = "Instruction: "

---@param label string
---@return integer width the label takes from the row it opens
function M.label_width(label)
	return vim.api.nvim_strwidth(label)
end

---Tints the row, setting the user's turn apart from the agent's answer
---@param buf integer
---@param namespace integer
---@param row integer 0-based
function M.tint(buf, namespace, row)
	vim.api.nvim_buf_set_extmark(buf, namespace, row, 0, {
		line_hl_group = "Insitu_history_prompt",
	})
end

---Opens the row with a label, inline, so the row's text starts after it and
---the rows under it start at the window's edge
---@param buf integer
---@param namespace integer
---@param row integer 0-based
---@param label string
function M.label(buf, namespace, row, label)
	vim.api.nvim_buf_set_extmark(buf, namespace, row, 0, {
		virt_text = { { label, "Insitu_history_label" } },
		virt_text_pos = "inline",
		-- the label brings no background of its own, so the row's carries
		-- through rather than being replaced by the window's
		hl_mode = "combine",
		-- over the selection's own highlights, which start at the column
		priority = 200,
	})
end

---Notes something about the row, aligned right, where a label would be in the
---way of the row's own text
---@param buf integer
---@param namespace integer
---@param row integer 0-based
---@param note string
---@param fits boolean false when the row is too wide to hold it as well, so
---the note follows the text rather than covering it
function M.note(buf, namespace, row, note, fits)
	vim.api.nvim_buf_set_extmark(buf, namespace, row, 0, {
		virt_text = { { note, "Insitu_history_label" } },
		virt_text_pos = fits and "right_align" or "eol",
		-- the note sits in the row's tint, not beside it
		hl_mode = "combine",
		priority = 200,
	})
end

---@param buf integer
---@param namespace integer
---@return boolean decorated True for a float that is being refocused, whose
---buffer is decorated and scrolled already
function M.decorated(buf, namespace)
	return next(vim.api.nvim_buf_get_extmarks(buf, namespace, 0, -1, {})) ~= nil
end

return M
