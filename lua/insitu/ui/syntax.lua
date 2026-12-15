local M = {}

---Gives rows already in a buffer the highlights of another language.
---Neovim keeps one treesitter highlighter per buffer, so a buffer shown as
---markdown cannot also be parsed as C: the captures are copied in as extmarks
---instead. The text is a snapshot, which is all the history shows
---@param buf integer the buffer holding the rows
---@param namespace integer
---@param start_row integer 0-based row the text starts at
---@param text string the rows, exactly as they are in the buffer
---@param filetype string? the filetype the text came from
function M.apply(buf, namespace, start_row, text, filetype)
	local lang = filetype and vim.treesitter.language.get_lang(filetype)
	if not lang or not pcall(vim.treesitter.language.add, lang) then
		return
	end
	local ok, parser = pcall(vim.treesitter.get_string_parser, text, lang)
	if not ok or not parser then
		return
	end
	parser:parse(true)
	-- a tree per language, so a language injected into the text is covered too
	parser:for_each_tree(function(tree, ltree)
		local query = vim.treesitter.query.get(ltree:lang(), "highlights")
		if not query then
			return
		end
		for id, node in query:iter_captures(tree:root(), text) do
			local start, start_col, stop, stop_col = node:range()
			-- @capture.lang is what the highlighter itself resolves to
			pcall(
				vim.api.nvim_buf_set_extmark,
				buf,
				namespace,
				start_row + start,
				start_col,
				{
					end_row = start_row + stop,
					end_col = stop_col,
					hl_group = ("@%s.%s"):format(
						query.captures[id],
						ltree:lang()
					),
					-- the same priority the highlighter uses, under any decoration
					priority = 100,
				}
			)
		end
	end)
end

return M
