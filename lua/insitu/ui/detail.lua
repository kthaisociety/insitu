local config = require("insitu.config")
local float = require("insitu.ui.float")
local task = require("insitu.task")
local text = require("insitu.ui.text")
local turn = require("insitu.ui.turn")

local FOCUS_ID = "insitu.detail"

local namespace = vim.api.nvim_create_namespace("insitu.detail")

--- Task -> its open float. Weak so closed tasks are collected
---@type table<insitu.Task, integer>
local floats = setmetatable({}, { __mode = "k" })

-- the float outlives the task's own decoration, so it is closed from here
task.subscribe(function(t, _, status)
	if status ~= "closed" then
		return
	end
	local win = floats[t]
	if win and vim.api.nvim_win_is_valid(win) then
		vim.api.nvim_win_close(win, true)
	end
	floats[t] = nil
end)

local M = {}

---What the user typed on top of the prompt, when there is any and the config
---asks for it. Without it the float is the agent's answer alone
---@param t insitu.Task
---@return string?
local function instructions(t)
	if not config.get().show_detail_instructions then
		return nil
	end
	local typed = t.instructions and vim.trim(t.instructions) or ""
	return typed ~= "" and typed or nil
end

---Shows the task's full answer in a float, under the instructions that asked
---for it. Again focuses it
---@param t insitu.Task
function M.open(t)
	local lines = {}
	local typed = instructions(t)
	if typed then
		-- the label takes the width of the row it opens
		lines = text.wrap_lines(
			{ typed },
			float.MAX_WIDTH - turn.label_width(turn.INSTRUCTION)
		)
		-- a blank line sets the answer apart from what asked for it
		lines[#lines + 1] = ""
	end
	-- the answer's rows are wrapped here, not by the window, so j and k walk
	-- the text
	local answer_from = #lines
	vim.list_extend(lines, text.wrap_lines(t.detail(t), float.MAX_WIDTH))

	local buf, win = float.open(lines, FOCUS_ID, false, {
		title = "Detailed response",
		footer = t.state.agent and ("agent %d"):format(t.state.agent) or nil,
	})
	if win then
		floats[t] = win
	end
	-- focusing an open float returns its buffer, already decorated
	if not buf or not typed or turn.decorated(buf, namespace) then
		return
	end
	-- the instructions show as typed, markdown would conceal their brackets
	vim.treesitter
		.get_parser(buf)
		:set_included_regions({ { { answer_from, 0, #lines, 0 } } })
	for row = 0, answer_from - 2 do
		turn.tint(buf, namespace, row)
	end
	turn.label(buf, namespace, 0, turn.INSTRUCTION)
end

return M
