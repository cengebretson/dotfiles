vim.keymap.set({ "n", "x" }, "<CR>", function()
	if vim.bo.buftype == "" and vim.treesitter.get_parser() then
		vim.treesitter.select("parent")
	end
end, { desc = "Select or expand treesitter node" })

local function selection()
	return vim.fn.getregionpos(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
end

vim.keymap.set("x", "<BS>", function()
	if vim.bo.buftype ~= "" then return end
	local before = selection()
	if vim.treesitter.get_parser() then
		vim.treesitter.select("child")
	end
	if vim.deep_equal(before, selection()) then
		vim.cmd.normal({ vim.keycode("<Esc>"), bang = true })
	end
end, { desc = "Shrink treesitter selection or exit at leaf" })
