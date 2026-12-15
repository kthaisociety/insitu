local mark = require("insitu.selection.mark")

local M = {}

---@param selection insitu.Selection
---@return boolean undone True when undo reverted the selection's last write
function M.is_undone(selection)
	return selection.seq ~= nil
		and vim.api.nvim_buf_is_valid(selection.buffer)
		and vim.api.nvim_buf_call(selection.buffer, vim.fn.changenr)
			< selection.seq
end

---Keeps the selection on its own text while the user edits the buffer,
---and calls on_delete once when that text is deleted or its write undone.
---A selection that never had text goes with its line instead
---@param selection insitu.Selection
---@param on_delete fun()
function M.watch(selection, on_delete)
	local fired = false
	---@return integer? row of a selection that never had text
	local function empty_row()
		if selection.text ~= "" or selection.seq then
			return nil
		end
		local current = mark.get(selection)
		return current and current[1]
	end
	-- the marks have moved by the time on_lines runs, so keep the row the
	-- change started from
	local start_row = empty_row()
	vim.api.nvim_buf_attach(selection.buffer, false, {
		on_lines = function(_, _, _, first, last_old, last_new)
			if fired or not mark.get(selection) then
				return true -- detach
			end
			-- the change took lines away, the selection's among them
			local line_gone = start_row ~= nil
				and not selection.seq
				and start_row >= first
				and start_row < last_old
				and last_new < last_old
			start_row = empty_row()
			if selection.writing then
				return
			end
			-- on_lines runs inside the change, check once it is done
			vim.schedule(function()
				if fired then
					return
				end
				if
					line_gone
					or mark.is_deleted(selection)
					or M.is_undone(selection)
				then
					fired = true
					return on_delete()
				end
				-- deleting the last selected line moves the end to the start of
				-- the next line, where lines the user adds would join the selection
				local current = mark.get(selection)
				local details = current and current[3]
				if
					details
					and details.end_col == 0
					and details.end_row > current[1]
				then
					local row = details.end_row - 1
					local line = vim.api.nvim_buf_get_lines(
						selection.buffer,
						row,
						row + 1,
						false
					)[1]
					mark.set_end(selection, current, row, #line)
				end
			end)
		end,
	})
end

return M
