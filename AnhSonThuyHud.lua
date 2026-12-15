local ok, err = pcall(function()
	local httpGet = (syn and syn.request) and nil or (game and game.HttpGet)
	if type(httpGet) ~= "function" then
		error("Thieu ham game:HttpGet trong moi truong hien tai")
	end
	local src = game:HttpGet("https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonThuyHud.lua")
	if type(src) ~= "string" or #src == 0 then
		error("Khong lay duoc ma nguon tu GitHub")
	end
	local fn = loadstring(src)
	if type(fn) ~= "function" then
		error("loadstring tra ve nil (kiem tra ten file hoa/thuong tren GitHub)")
	end
	fn()
end)
if not ok then
	warn("[AnhSonThuyHud Loader Error]:", err)
end
