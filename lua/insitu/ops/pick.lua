local explain = require("insitu.ops.explain")
local implement = require("insitu.ops.implement")
local replace = require("insitu.ops.replace")
local selection = require("insitu.selection")

-- the modifier, appended to the name of the operation it runs
local PROMPT = " + prompt"

---Every combination of operation and modifier, including the ones that have a
---key of their own. Ordered by what the agent may touch
local entries = {
	{
		name = "explain",
		desc = "read: explain in virtual lines, never touching the buffer",
		run = explain,
	},
	{
		name = "explain" .. PROMPT,
		desc = "explain, asking for instructions first",
		run = explain,
		opts = { instruct = true },
	},
	{
		name = "replace",
		desc = "write here: the answer replaces the selection",
		run = replace,
	},
	{
		name = "replace" .. PROMPT,
		desc = "replace, asking for instructions first",
		run = replace,
		opts = { instruct = true },
	},
	{
		name = "implement",
		desc = "write anywhere: carry out the selection, editing files",
		run = implement,
	},
	{
		name = "implement" .. PROMPT,
		desc = "implement, asking for instructions first",
		run = implement,
		opts = { instruct = true },
	},
	{
		name = "cut",
		desc = "write anywhere, consuming the selection: implement, then cut",
		run = implement,
		opts = { cut = true },
	},
	{
		name = "cut" .. PROMPT,
		desc = "implement and cut, asking for instructions first",
		run = implement,
		opts = { cut = true, instruct = true },
	},
}

-- the names line up, so the descriptions read as a column
local width = 0
for _, entry in ipairs(entries) do
	width = math.max(width, #entry.name)
end

---@param entry table
---@return string
local function format_entry(entry)
	return ("%-" .. width .. "s  %s"):format(entry.name, entry.desc)
end

---Picks an operation from a list. For the combinations without a key
return function()
	-- vim.ui.select runs its callback once visual mode is gone, so the range
	-- has to be captured here
	local sel = selection.create()
	if not sel then
		return
	end

	vim.ui.select(entries, {
		prompt = "insitu",
		format_item = format_entry,
	}, function(entry)
		if not entry then
			-- nothing ran, so the mark is of no use. Left behind it would hide
			-- the task of any selection within it from the cursor
			selection.release(sel)
			return
		end
		entry.run(
			vim.tbl_extend("force", entry.opts or {}, { selection = sel })
		)
	end)
end
