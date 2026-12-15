pcall(function()
	local url

	if game.PlaceId == 2753915549 or game.PlaceId == 4442272183 or game.PlaceId == 7449423635 then
		url = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
	elseif game.GameId == 994732206 then
		url = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
	else
		url = "https://raw.githubusercontent.com/AnhSonHUD/AnhSonHUD/refs/heads/main/AnhSonHUD.lua"
	end

	loadstring(game:HttpGet(url))()
end)
