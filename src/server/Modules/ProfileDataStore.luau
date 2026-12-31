--!strict
-- ProfileDataStore: membaca dan menulis data profil ke DataStore dengan session lock,
-- supaya satu profil tidak pernah dipakai dua server sekaligus. Hanya dipakai ProfileStore.
-- Key: "player_<UserId>" berisi { Data, Lock }, dan "trade_<id>" berisi hasil akhir satu trade.

local HttpService = game:GetService("HttpService")

export type Store = {
	UpdateAsync: (self: any, key: string, transform: (old: any) -> (any, { number }?)) -> any,
}

export type AcquireStatus = "Ok" | "Locked" | "Unsupported" | "Error"
export type WriteStatus = "Ok" | "LockLost" | "Error"
export type TradeOutcome = "Committed" | "Aborted"

local LOCK_TIMEOUT = 300 -- detik; harus jauh lebih lama dari jeda perpanjangan lock di ProfileStore
local MAX_ATTEMPTS = 5

local function getKey(userId: number): string
	return `player_{userId}`
end

local function updateWithRetry(store: Store, key: string, transform: (old: any) -> (any, { number }?)): boolean
	for attempt = 1, MAX_ATTEMPTS do
		local ok, err = pcall(function()
			store:UpdateAsync(key, transform)
		end)
		if ok then
			return true
		end
		warn(`[ProfileDataStore] {key} percobaan {attempt}/{MAX_ATTEMPTS} gagal: {err}`)
		if attempt < MAX_ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

-- Data tanpa SchemaVersion dianggap versi 0.
local function getSchemaVersion(data: any): number
	return if type(data) == "table" and type(data.SchemaVersion) == "number" then data.SchemaVersion else 0
end

local ProfileDataStore = {}

-- Mengunci profil untuk token ini dan mengembalikan data tersimpan (nil untuk pemain baru).
-- Data dengan SchemaVersion di atas maxSchemaVersion ditolak tanpa diubah: server ini belum mengenal isinya.
function ProfileDataStore.Acquire(
	store: Store,
	userId: number,
	token: string,
	maxSchemaVersion: number
): (AcquireStatus, any)
	local status: AcquireStatus = "Error"
	local data: any = nil
	local ok = updateWithRetry(store, getKey(userId), function(old: any): (any, { number }?)
		data = nil
		if old ~= nil and (type(old) ~= "table" or getSchemaVersion(old.Data) > maxSchemaVersion) then
			status = "Unsupported"
			return nil
		end
		local lock = old and old.Lock
		if lock and lock.Token ~= token and os.time() - lock.Time < LOCK_TIMEOUT then
			status = "Locked"
			return nil
		end
		status = "Ok"
		data = old and old.Data
		return { Data = data, Lock = { Token = token, Time = os.time() } }, { userId }
	end)
	if not ok then
		return "Error", nil
	end
	return status, data
end

-- Menulis data hanya jika token masih memegang lock. release = true sekaligus melepas lock.
function ProfileDataStore.Write(store: Store, userId: number, token: string, data: any, release: boolean): WriteStatus
	local status: WriteStatus = "Error"
	local ok = updateWithRetry(store, getKey(userId), function(old: any): (any, { number }?)
		if type(old) ~= "table" or not old.Lock or old.Lock.Token ~= token then
			status = "LockLost"
			return nil
		end
		status = "Ok"
		local lock = if release then nil else { Token = token, Time = os.time() }
		return { Data = data, Lock = lock }, { userId }
	end)
	return if ok then status else "Error"
end

-- Memperpanjang lock tanpa mengubah data yang tersimpan, hanya jika token masih memegang lock.
function ProfileDataStore.RenewLock(store: Store, userId: number, token: string): WriteStatus
	local status: WriteStatus = "Error"
	local ok = updateWithRetry(store, getKey(userId), function(old: any): (any, { number }?)
		if type(old) ~= "table" or not old.Lock or old.Lock.Token ~= token then
			status = "LockLost"
			return nil
		end
		status = "Ok"
		old.Lock.Time = os.time()
		return old, { userId }
	end)
	return if ok then status else "Error"
end

-- Menetapkan hasil akhir satu trade, sekali untuk selamanya. Jika sudah pernah ditetapkan, proposed diabaikan.
-- Mengembalikan hasil yang berlaku. "Error" berarti hasilnya belum diketahui, bukan batal: tanyakan lagi nanti.
function ProfileDataStore.DecideTrade(store: Store, tradeId: string, proposed: TradeOutcome): TradeOutcome | "Error"
	local outcome: TradeOutcome = proposed
	local ok = updateWithRetry(store, `trade_{tradeId}`, function(old: any): (any, { number }?)
		if old ~= nil then
			outcome = if old == "Committed" then "Committed" else "Aborted"
			return nil
		end
		outcome = proposed
		return proposed
	end)
	return if ok then outcome else "Error"
end

-- Pengganti DataStore di memori. Data lewat JSON, sama seperti DataStore asli.
function ProfileDataStore.CreateMemoryStore(): Store
	local entries: { [string]: string } = {}
	return {
		UpdateAsync = function(_self: any, key: string, transform: (old: any) -> (any, { number }?)): any
			local encoded = entries[key]
			local new = transform(if encoded then HttpService:JSONDecode(encoded) else nil)
			if new ~= nil then
				entries[key] = HttpService:JSONEncode(new)
			end
			return new
		end,
	}
end

return table.freeze(ProfileDataStore)
