--!strict
-- ProfileMigration.luau
-- Lossless Schema v1 -> v2 -> v3 -> v4 migration, reconciliation,
-- checksum verification, and non-mutating dry-run validation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Modules = ReplicatedStorage:WaitForChild("Modules")
local GameConfig = require(Modules:WaitForChild("GameConfig"))
local SchemaV4 = require(Modules:WaitForChild("Data"):WaitForChild("SchemaV4"))

local ProfileMigration = {}

export type MigrationReport = {
	FromVersion: number,
	ToVersion: number,
	ChecksumMatched: boolean,
	RepairedCount: number,
	RepairNotes: { string },
	FatalError: string?,
}

---------------------------------------------------------------------
-- STEP 1: LOSS-LESS V1 -> V2 (Flat garage -> per-car GarageSlots)
---------------------------------------------------------------------
local function migrateV1ToV2(data: { [string]: any })
	local v1OwnedCars = if type(data.OwnedCars) == "table" then data.OwnedCars else { civic_92 = true }
	local v1Selected = if type(data.SelectedCar) == "string" and GameConfig.FindCarById(data.SelectedCar)
		then data.SelectedCar
		else "civic_92"
	v1OwnedCars[v1Selected] = true
	v1OwnedCars.civic_92 = true

	local garageSlots: { [string]: any } = {}
	for carId, isOwned in pairs(v1OwnedCars) do
		if isOwned == true and type(carId) == "string" and GameConfig.FindCarById(carId) then
			local slot = SchemaV4.CreateDefaultCarSlot(carId)
			if type(data.OwnedUpgrades) == "table" then
				for upgId, owned in pairs(data.OwnedUpgrades) do
					if owned == true then
						slot.OwnedUpgrades[upgId] = true
					end
				end
			end
			if type(data.Equipped) == "table" then
				for cat, eqId in pairs(data.Equipped) do
					slot.Equipped[cat] = eqId
				end
			end
			if type(data.Tuning) == "table" then
				for k, v in pairs(data.Tuning) do
					(slot.Tuning :: any)[k] = v
				end
			end
			if type(data.Cosmetics) == "table" then
				if carId == v1Selected then
					slot.Cosmetics = SchemaV4.DeepCopy(data.Cosmetics)
				else
					if type(data.Cosmetics.RimColor) == "table" then
						slot.Cosmetics.RimColor = SchemaV4.DeepCopy(data.Cosmetics.RimColor)
					end
					if type(data.Cosmetics.Spoiler) == "string" then
						slot.Cosmetics.Spoiler = data.Cosmetics.Spoiler
					end
					if type(data.Cosmetics.RideHeight) == "number" then
						slot.Cosmetics.RideHeight = data.Cosmetics.RideHeight
					end
				end
			end
			if carId == v1Selected and type(data.Stats) == "table" then
				slot.BestQuarterET = tonumber(data.Stats.BestQuarterET) or 99.999
				slot.BestEighthET = tonumber(data.Stats.BestEighthET) or 99.999
				slot.BestTrapMPH = tonumber(data.Stats.BestTrapMPH) or 0
			end
			local cleanSlot = SchemaV4.ReconcileCarSlot(carId, slot)
			garageSlots[carId] = cleanSlot
		end
	end

	data.GarageSlots = garageSlots
	data.OwnedCars = {}
	for carId in pairs(garageSlots) do
		data.OwnedCars[carId] = true
	end
	data.SelectedCar = v1Selected
	data.SchemaVersion = 2

	-- Clean up legacy flat fields
	data.Equipped = nil
	data.OwnedUpgrades = nil
	data.Cosmetics = nil
	data.Tuning = nil
end

---------------------------------------------------------------------
-- STEP 2: V2 -> V3 (Retention, Monetization, Season, PvP defaults)
---------------------------------------------------------------------
local function migrateV2ToV3(data: { [string]: any })
	local def = SchemaV4.CreateDefaultProfile()
	for _, section in ipairs({ "Retention", "Monetization", "Season", "PvP" }) do
		if type(data[section]) ~= "table" then
			data[section] = SchemaV4.DeepCopy((def :: any)[section])
		else
			SchemaV4.FillMissing(data[section], (def :: any)[section])
		end
	end
	data.SchemaVersion = 3
end

---------------------------------------------------------------------
-- STEP 3: V3 -> V4 (Settings, Story branches/collectibles, ProvisionalMatches, TournamentReplays)
---------------------------------------------------------------------
local function migrateV3ToV4(data: { [string]: any })
	local def = SchemaV4.CreateDefaultProfile()
	if type(data.Settings) ~= "table" then
		data.Settings = SchemaV4.DeepCopy(def.Settings)
	else
		SchemaV4.FillMissing(data.Settings, def.Settings)
	end
	if type(data.TournamentReplays) ~= "table" then
		data.TournamentReplays = {}
	end
	if type(data.Story) == "table" then
		SchemaV4.FillMissing(data.Story, def.Story)
	end
	if type(data.PvP) == "table" then
		if data.PvP.ProvisionalMatches == nil then
			-- Seed ProvisionalMatches from existing PvP match history so veterans aren't treated as provisional
			local priorMatches = math.floor((tonumber(data.PvP.Wins) or 0) + (tonumber(data.PvP.Losses) or 0))
			data.PvP.ProvisionalMatches = math.max(0, priorMatches)
		end
	end
	data.SchemaVersion = SchemaV4.VERSION
end

---------------------------------------------------------------------
-- MAIN MIGRATE & RECONCILE PIPELINE
---------------------------------------------------------------------
function ProfileMigration.MigrateAndReconcile(saved: any, playerLabel: string?): (any, MigrationReport)
	local report: MigrationReport = {
		FromVersion = 0,
		ToVersion = SchemaV4.VERSION,
		ChecksumMatched = true,
		RepairedCount = 0,
		RepairNotes = {},
		FatalError = nil,
	}

	if type(saved) ~= "table" then
		local fresh = SchemaV4.CreateDefaultProfile()
		fresh._Checksum = SchemaV4.ComputeCriticalChecksum(fresh)
		return fresh, report
	end

	local data = SchemaV4.DeepCopy(saved)
	local fromVersion = tonumber(data.SchemaVersion) or 1
	report.FromVersion = fromVersion

	-- Verify existing v4 critical-field checksum before mutating
	if fromVersion >= 4 and type(data._Checksum) == "string" and data._Checksum ~= "" then
		local okHash, storedHash, computedHash = SchemaV4.VerifyChecksum(data)
		report.ChecksumMatched = okHash
		if not okHash then
			warn(
				string.format(
					"[ProfileMigration] Critical checksum mismatch for %s (stored=%s, computed=%s) — logging & reconciling safely.",
					tostring(playerLabel or "unknown"),
					storedHash,
					computedHash
				)
			)
		end
	end

	if fromVersion < 2 or type(data.GarageSlots) ~= "table" then
		migrateV1ToV2(data)
	end
	if fromVersion < 3 then
		migrateV2ToV3(data)
	end
	if fromVersion < 4 then
		migrateV3ToV4(data)
	end

	local _isHealthy, repairedCount, fatalErr, repairNotes = SchemaV4.ValidateAndRepair(data)
	report.RepairedCount = repairedCount
	report.RepairNotes = repairNotes
	report.FatalError = fatalErr

	if fatalErr then
		warn(
			string.format(
				"[ProfileMigration] Fatal validation error for %s: %s",
				tostring(playerLabel or "unknown"),
				fatalErr
			)
		)
	else
		data._Checksum = SchemaV4.ComputeCriticalChecksum(data)
	end

	return data, report
end

---------------------------------------------------------------------
-- DRY-RUN VALIDATION MODE (Non-mutating verification for tests/audits)
---------------------------------------------------------------------
function ProfileMigration.DryRunValidate(rawSaved: any): (boolean, MigrationReport, any)
	local cloned = SchemaV4.DeepCopy(rawSaved)
	local migrated, report = ProfileMigration.MigrateAndReconcile(cloned, "DryRun")
	local ok = (report.FatalError == nil) and (migrated.SchemaVersion == SchemaV4.VERSION)
	return ok, report, migrated
end

return ProfileMigration
