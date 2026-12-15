local M = {}

function M.coalesce(clauses)
	local ret = {}
	for i = 1, #clauses do
		local s = clauses[i]
		if type(s) == "string" and s ~= "" then
			ret[#ret + 1] = vim.trim(s)
		end
	end
	return table.concat(ret, "\n\n")
end

function M.clause(title, content)
	title = vim.trim(title or "")
	content = vim.trim(content or "")
	return ("<%s>\n%s\n</%s>"):format(title, content, title)
end

---Asks for extra instructions on the command line.
---Capture the selection before calling this: input leaves visual mode
---@param label? string prompt shown on the command line
---@return string? instructions nil when nothing was typed, which runs the
---operation as it would run without the modifier
---@return boolean cancelled The user pressed escape, so nothing should run
function M.input(label)
	-- leave visual mode so the prompt does not inherit the range
	vim.cmd("normal! \27")
	-- escape returns this, which no one types
	local CANCELLED = "\1"
	local text = vim.fn.input({
		prompt = label or ": ",
		cancelreturn = CANCELLED,
	})
	-- input leaves the typed text on the command line
	vim.cmd("echo '' | redraw")
	if text == CANCELLED then
		return nil, true
	end
	text = vim.trim(text)
	if text == "" then
		return nil, false
	end
	return text, false
end

return M
