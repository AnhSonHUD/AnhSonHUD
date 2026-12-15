pcall(function()
	local pagesUrl = "https://anhsonhud.pages.dev/AnhSonHud.lua"
	local rawFallback = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHud_Source.lua"
	local src = nil

	pcall(function()
		local got = game:HttpGet(pagesUrl)
		if type(got) == "string" and #got > 20 and not string.find(got, "loadstring", 1, true) then
			src = got
		end
	end)

	if not src then
		src = game:HttpGet(rawFallback)
	end

	local fn = loadstring(src)
	if type(fn) == "function" then
		fn()
	end
end)
