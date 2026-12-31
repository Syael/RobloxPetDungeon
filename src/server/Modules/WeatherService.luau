--!strict
-- ServerScriptService/Modules/WeatherService.luau
-- ModuleScript, supaya bisa di-require. Siklus cuaca mulai saat modul pertama kali dimuat.
-- Mengatur siklus cuaca global (Clear, Rain, Sunburst, SporeNight),
-- sinkronisasi ke klien via Attribute di ReplicatedStorage,
-- serta peluang mutasi panen untuk PlotService. Bonus damage cuaca ada di PetCatalog (WeatherDamageBonus).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PetCatalog = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PetCatalog"))

type WeatherType = PetCatalog.WeatherType

local WeatherService = {}

-- =====================
-- KONFIGURASI SIKLUS & PELUANG
-- =====================
local WEATHER_CYCLE_SECONDS = 180 -- Ganti cuaca setiap 3 menit

local WEATHER_WEIGHTS: { { Weather: WeatherType, Weight: number } } = {
	{ Weather = "Clear", Weight = 45 },
	{ Weather = "Rain", Weight = 25 },
	{ Weather = "Sunburst", Weight = 20 },
	{ Weather = "SporeNight", Weight = 10 },
}

-- Bonus peluang mutasi saat panen di PlotService
local WEATHER_MUTATION_MAP: { [WeatherType]: { MutationId: string, BonusChance: number } } = {
	Clear = { MutationId = "None", BonusChance = 0.00 },
	Rain = { MutationId = "Dewlit", BonusChance = 0.20 },
	Sunburst = { MutationId = "Sunburst", BonusChance = 0.20 },
	SporeNight = { MutationId = "Spore", BonusChance = 0.25 },
}

-- =====================
-- STATE SERVER
-- =====================
local currentWeather: WeatherType = "Clear"
local weatherEndsAt: number = os.time() + WEATHER_CYCLE_SECONDS

local function syncToClients()
	ReplicatedStorage:SetAttribute("ActiveWeather", currentWeather)
	ReplicatedStorage:SetAttribute("WeatherEndsAt", weatherEndsAt)
end

local function pickRandomWeather(): WeatherType
	local totalWeight = 0
	for _, entry in ipairs(WEATHER_WEIGHTS) do
		totalWeight += entry.Weight
	end

	local roll = math.random(1, totalWeight)
	local acc = 0
	for _, entry in ipairs(WEATHER_WEIGHTS) do
		acc += entry.Weight
		if roll <= acc then
			return entry.Weather
		end
	end
	return "Clear"
end

-- =====================
-- API PUBLIK (UNTUK PlotService & DungeonService)
-- =====================
function WeatherService.GetCurrentWeather(): WeatherType
	return currentWeather
end

function WeatherService.GetTimeRemaining(): number
	return math.max(0, weatherEndsAt - os.time())
end

-- Dipanggil oleh PlotService saat panen / roll mutasi
function WeatherService.RollWeatherMutation(): string?
	local rule = WEATHER_MUTATION_MAP[currentWeather]
	if not rule or rule.BonusChance <= 0 then
		return nil
	end
	if math.random() <= rule.BonusChance then
		return rule.MutationId
	end
	return nil
end

-- =====================
-- INISIALISASI LOOP CUACA
-- =====================
syncToClients()

task.spawn(function()
	while true do
		task.wait(WEATHER_CYCLE_SECONDS)
		currentWeather = pickRandomWeather()
		weatherEndsAt = os.time() + WEATHER_CYCLE_SECONDS
		syncToClients()
	end
end)

return WeatherService