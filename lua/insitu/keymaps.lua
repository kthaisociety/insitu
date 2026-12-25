local agent = require("insitu.agent")
local detail = require("insitu.ui.detail")
local state = require("insitu.agent.state")
local task = require("insitu.task")
local ops = require("insitu.ops")

local M = {}

---The agent id an admin mapping acts on: a count is the id, no count is the
---selected agent. A count cannot be 0, so ids stay 1-based
---@return integer?
local function target_agent()
	return vim.v.count > 0 and vim.v.count or state.get_selected()
end

function M.setup()
	-- Operations, keyed by what the agent may touch. Each takes the visual
	-- selection, or the current line when there is none

	vim.keymap.set({ "n", "x" }, "<leader>ax", function()
		ops.explain()
	end, {
		desc = "insitu read: explain the selection in virtual lines",
	})

	vim.keymap.set({ "n", "x" }, "<leader>aX", function()
		ops.explain({ instruct = true })
	end, {
		desc = "insitu read: explain, asking for instructions first",
	})

	vim.keymap.set({ "n", "x" }, "<leader>ar", function()
		ops.replace()
	end, {
		desc = "insitu write here: replace the selection with the answer",
	})

	vim.keymap.set({ "n", "x" }, "<leader>aR", function()
		ops.replace({ instruct = true })
	end, {
		desc = "insitu write here: replace, asking for instructions first",
	})

	vim.keymap.set({ "n", "x" }, "<leader>ai", function()
		ops.implement()
	end, {
		desc = "insitu write anywhere: carry out the selection, editing files",
	})

	vim.keymap.set({ "n", "x" }, "<leader>aI", function()
		ops.implement({ instruct = true })
	end, {
		desc = "insitu write anywhere: implement, asking for instructions first",
	})

	vim.keymap.set({ "n", "x" }, "<leader>ac", function()
		ops.implement({ cut = true })
	end, {
		desc = "insitu write anywhere: implement and cut the prompt",
	})

	vim.keymap.set({ "n", "x" }, "<leader>aC", function()
		ops.implement({ cut = true, instruct = true })
	end, {
		desc = "insitu write anywhere: implement and cut, asking for instructions first",
	})

	vim.keymap.set({ "n", "x" }, "<leader>a?", function()
		ops.pick()
	end, {
		desc = "insitu: list every operation, to discover them, and run one",
	})

	-- Tasks

	vim.keymap.set({ "n", "x" }, "<C-c>", ops.close, {
		desc = "Close the task under the cursor",
	})

	vim.keymap.set({ "n" }, "<leader>ad", function()
		local t = task.get_from_cursor()
		-- nothing to show without a task, so the mapping does nothing
		if t then
			detail.open(t)
		end
	end, {
		desc = "insitu (d)etails: full response of the task under the cursor. Again to focus it",
	})

	-- Agent administration. A count is the agent id, no count is the selected
	-- agent

	vim.keymap.set({ "n" }, "<leader>amn", function()
		agent.create_agent()
	end, { desc = "insitu agent (n)ew: create an agent" })

	vim.keymap.set({ "n" }, "<leader>ams", function()
		if vim.v.count > 0 then
			return agent.select_agent(vim.v.count)
		end
		-- without a count there is nothing to select but what is already
		-- selected, so offer the live agents instead
		local ids = agent.list()
		if #ids == 0 then
			return vim.notify("insitu: no agents", vim.log.levels.INFO)
		end
		local selected = state.get_selected()
		local states = state.get_all()
		vim.ui.select(ids, {
			prompt = "insitu: select agent",
			format_item = function(id)
				return ("%s%d  %s"):format(
					id == selected and "* " or "  ",
					id,
					states[id] or "unknown"
				)
			end,
		}, function(id)
			if id then
				agent.select_agent(id)
			end
		end)
	end, { desc = "insitu agent (s)elect: select agent [count], or pick one" })

	vim.keymap.set({ "n" }, "<leader>amd", function()
		local id = target_agent()
		if id then
			agent.delete_agent(id)
		end
	end, { desc = "insitu agent (d)elete: delete agent [count]" })

	vim.keymap.set({ "n" }, "<leader>amc", function()
		local id = target_agent()
		if id then
			ops.cancel(id)
		end
	end, {
		desc = "insitu agent (c)ancel: cancel agent [count]'s running task. Weaker than close: the task stays",
	})

	vim.keymap.set({ "n" }, "<leader>amh", function()
		ops.history(target_agent())
	end, {
		desc = "insitu agent (h)istory: agent [count]'s prompts and answers in a float, with the cursor in it",
	})
end

return M
