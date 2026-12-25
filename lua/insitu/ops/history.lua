local agents = require("insitu.agent")
local float = require("insitu.ui.float")
local state = require("insitu.agent.state")
local syntax = require("insitu.ui.syntax")
local task = require("insitu.task")
local text = require("insitu.ui.text")
local turn = require("insitu.ui.turn")

local namespace = vim.api.nvim_create_namespace("insitu.history")

-- between a row's text and a note aligned to the right of it
local LABEL_GAP = 2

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
			label = turn.INSTRUCTION,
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

---Opens an agent's prompts and answers in a float, with the cursor in it
---@param id? integer defaults to the selected agent
return function(id)
	local agent_id = id or state.get_selected()
	local agent = agents.get_agent(agent_id)
	if not agent then
		return vim.notify("no agent selected", vim.log.levels.ERROR)
	end

	local history = task.history(agent)

	local lines = {}
	local labels = {} -- row, 0-based -> the label that opens it
	local notes = {} -- row, 0-based -> what to say about it, aligned right
	local code = {} -- the selections, to highlight once the buffer is there
	local prompt_rows = {}
	local answer_ranges = {}
	local latest -- first row of the last prompt, 1-based
	for _, t in ipairs(history) do
		latest = #lines + 1
		local selection_row
		for _, part in ipairs(parts(t)) do
			-- the label opens the part, inline, so the row it names starts
			-- after it. The rows under it start at the window's edge
			labels[#lines] = part.label
			local body
			if part.code then
				selection_row = #lines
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
					float.MAX_WIDTH - turn.label_width(part.label)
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
		local stopped = t.outcome ~= nil and t.outcome ~= "done"
		-- with no answer to qualify, the note goes on the turn itself: a
		-- prompt the agent never answered looks like one that needed no answer
		if stopped and response == "" and selection_row then
			notes[selection_row] = t.outcome
		end
		if response ~= "" then
			lines[#lines + 1] = ""
			local first = #lines
			-- an answer that stopped early must not pass for a whole one
			if stopped then
				labels[first] = ("(%s) "):format(t.outcome)
			end
			vim.list_extend(
				lines,
				text.wrap_lines(vim.split(response, "\n"), float.MAX_WIDTH)
			)
			answer_ranges[#answer_ranges + 1] = { first, 0, #lines, 0 }
		end
		lines[#lines + 1] = ""
	end

	-- the window is measured from the lines alone, so the labels and notes
	-- drawn over them have to be added back
	local min_width = 0
	for row, line in ipairs(lines) do
		local label = labels[row - 1]
		local note = notes[row - 1]
		min_width = math.max(
			min_width,
			vim.api.nvim_strwidth(line)
				+ (label and vim.api.nvim_strwidth(label) or 0)
				+ (note and vim.api.nvim_strwidth(note) + LABEL_GAP or 0)
		)
	end

	-- the lines are wrapped here, not by the window, so j and k walk the text
	local buf, win = float.open(lines, "history", false, {
		title = "History",
		footer = ("agent %d"):format(agent_id),
		min_width = min_width,
		-- the history is read, so the cursor belongs in it
		focus = true,
	})
	-- focusing an open float returns its buffer, already decorated and scrolled
	if not buf or turn.decorated(buf, namespace) then
		return
	end
	for _, row in ipairs(prompt_rows) do
		turn.tint(buf, namespace, row)
	end
	-- the selection reads as it does in the file it came from
	for _, block in ipairs(code) do
		syntax.apply(buf, namespace, block.row, block.text, block.filetype)
	end
	-- the labels are virtual, so the text stays the user's own to yank
	for row, label in pairs(labels) do
		turn.label(buf, namespace, row, label)
	end
	for row, note in pairs(notes) do
		local label = labels[row]
		local taken = vim.api.nvim_strwidth(lines[row + 1])
			+ (label and vim.api.nvim_strwidth(label) or 0)
			+ vim.api.nvim_strwidth(note)
			+ LABEL_GAP
		turn.note(buf, namespace, row, note, taken <= float.MAX_WIDTH)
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
