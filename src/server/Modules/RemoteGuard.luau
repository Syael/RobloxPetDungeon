--!strict
-- RemoteGuard: membungkus handler RemoteFunction dengan batas frekuensi per pemain,
-- validasi argumen, dan penanganan error, supaya client tidak bisa membanjiri atau merusak server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.RemotesBootstrap)

type Handler = (player: Player, ...any) -> Remotes.Result

export type Options = {
	Cooldown: number?, -- jeda minimal antar panggilan (detik); nil jika handler memakai Allow sendiri
	Args: { (value: any) -> boolean }, -- satu validator per argumen, jumlahnya harus pas
}

local lastCallTables: { { [Player]: number } } = {}
local lastCallsByAction: { [string]: { [Player]: number } } = {}

Players.PlayerRemoving:Connect(function(player)
	for _, lastCalls in lastCallTables do
		lastCalls[player] = nil
	end
end)

local function process(options: Options, handler: Handler, player: Player, ...: any): Remotes.Result
	if select("#", ...) ~= #options.Args then
		return { Ok = false, Error = "BadRequest" }
	end
	for index, isValid in options.Args do
		if not isValid((select(index, ...))) then
			return { Ok = false, Error = "BadRequest" }
		end
	end
	return handler(player, ...)
end

local function tryCall(lastCalls: { [Player]: number }, player: Player, cooldown: number): boolean
	local now = os.clock()
	local last = lastCalls[player]
	if last and now - last < cooldown then
		return false
	end
	lastCalls[player] = now
	return true
end

local RemoteGuard = {}

-- false jika pemain memanggil action yang sama lebih cepat dari cooldown (detik).
function RemoteGuard.Allow(player: Player, action: string, cooldown: number): boolean
	local lastCalls = lastCallsByAction[action]
	if not lastCalls then
		lastCalls = {}
		lastCallsByAction[action] = lastCalls
		table.insert(lastCallTables, lastCalls)
	end
	return tryCall(lastCalls, player, cooldown)
end

-- Error yang mungkin dibalas: "RateLimited", "BadRequest", "InternalError".
function RemoteGuard.Wrap(options: Options, handler: Handler): Handler
	local lastCalls: { [Player]: number } = {}
	table.insert(lastCallTables, lastCalls)

	return function(player: Player, ...: any): Remotes.Result
		if options.Cooldown and not tryCall(lastCalls, player, options.Cooldown) then
			return { Ok = false, Error = "RateLimited" }
		end

		-- Validator ikut di dalam pcall, supaya error-nya juga tidak bocor ke client.
		local ok, result = pcall(process, options, handler, player, ...)
		if not ok then
			-- Detail error hanya untuk log server, tidak dikirim ke client.
			warn(`[RemoteGuard] {result}`)
			return { Ok = false, Error = "InternalError" }
		end
		return result
	end
end

return table.freeze(RemoteGuard)
