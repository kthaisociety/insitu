local agents = require("insitu.agent")
local float = require("insitu.ui.float")
local state = require("insitu.agent.state")
local syntax = require("insitu.ui.syntax")
local task = require("insitu.task")
local text = require("insitu.ui.text")

local namespace = vim.api.nvim_create_namespace("insitu.history")

-- names the instructions, where the selection is named by its location
local INSTRUCTION = "Instruction: "

---What the user sent, in the order the agent received it: the instructions
---first, then the selection they apply to. Prose is reflowed to fit, code is
---not: the selection shows the lines as they are in the file, however long,
---and is reached by scrolling
---@param t insitu.Task
---@return { label: string, body: string, code: boolean }[]
local function parts(t)
	local out = {}
	if t.instructions and vim.trim(t.instructions) ~= "" then
		out[#out + 1] = {
			label = INSTRUCTION,
			body = vim.trim(t.instructions),
			code = false,
		}
	end
	-- the location names the selection, which is where the task ran
	out[#out + 1] = {
		label = ("[%s] "):format(t.location),
		body = vim.trim(t.prompt),
		code = true,
	}
	return out
end

---Opens an agent's prompts and answers in a float. Again focuses it
---@param id? integer defaults to the selected agent
return function(id)
	local agent = agents.get_agent(id or state.get_selected())
	if not agent then
		return vim.notify("no agent selected", vim.log.levels.ERROR)
	end

	local history = task.history(agent)

	local lines = {}
	local labels = {} -- row, 0-based -> the label that opens it
	local code = {} -- the selections, to highlight once the buffer is there
	local prompt_rows = {}
	local answer_ranges = {}
	local latest -- first row of the last prompt, 1-based
	for _, t in ipairs(history) do
		latest = #lines + 1
		for _, part in ipairs(parts(t)) do
			-- the label opens the part, inline, so the row it names starts
			-- after it. The rows under it start at the window's edge
			labels[#lines] = part.label
			local body
			if part.code then
				body = vim.split(part.body, "\r?\n")
				code[#code + 1] = {
					row = #lines,
					text = part.body,
					filetype = t.filetype,
				}
			else
				-- the label takes the width of the row it opens
				body = text.wrap_lines(
					{ part.body },
					float.MAX_WIDTH - vim.api.nvim_strwidth(part.label)
				)
			end
			for _, line in ipairs(body) do
				lines[#lines + 1] = line
				prompt_rows[#prompt_rows + 1] = #lines - 1
			end
		end
		-- the float drops trailing blank lines, so a task that answered
		-- nothing, i.e. implement, must leave no range past the end
		local response = vim.trim(t.response)
		if response ~= "" then
			lines[#lines + 1] = ""
			local first = #lines
			vim.list_extend(
				lines,
				text.wrap_lines(vim.split(response, "\n"), float.MAX_WIDTH)
			)
			answer_ranges[#answer_ranges + 1] = { first, 0, #lines, 0 }
		end
		lines[#lines + 1] = ""
	end

	-- the lines are wrapped here, not by the window, so j and k walk the text
	local buf, win = float.open(lines, "history", false)
	-- focusing an open float returns its buffer, already decorated and scrolled
	if
		not buf
		or next(vim.api.nvim_buf_get_extmarks(buf, namespace, 0, -1, {}))
	then
		return
	end
	for _, row in ipairs(prompt_rows) do
		vim.api.nvim_buf_set_extmark(buf, namespace, row, 0, {
			line_hl_group = "Insitu_history_prompt",
		})
	end
	-- the selection reads as it does in the file it came from
	for _, block in ipairs(code) do
		syntax.apply(buf, namespace, block.row, block.text, block.filetype)
	end
	-- the labels are virtual, so the text stays the user's own to yank
	for row, label in pairs(labels) do
		vim.api.nvim_buf_set_extmark(buf, namespace, row, 0, {
			virt_text = { { label, "Insitu_history_label" } },
			virt_text_pos = "inline",
			-- over the selection's own highlights, which start at the column
			priority = 200,
		})
	end
	-- prompts show as typed, markdown would conceal their brackets. With no
	-- answers there is no region, which would mean the whole buffer
	if #answer_ranges > 0 then
		vim.treesitter.get_parser(buf):set_included_regions({ answer_ranges })
	else
		vim.treesitter.stop(buf)
	end

	-- the long lines are read by scrolling sideways, so the cursor goes to
	-- the edge rather than keeping a margin there. How far each scroll jumps
	-- is 'sidescroll', which is the user's own, global setting
	vim.wo[win].sidescrolloff = 0

	vim.api.nvim_win_call(win, function()
		-- show the end, and the last prompt at the top only if it is cut off
		vim.cmd("normal! G")
		local top = vim.fn.line("w0")
		vim.api.nvim_win_set_cursor(0, { latest, 0 })
		if latest < top then
			vim.cmd("normal! zt")
		end
	end)
end
