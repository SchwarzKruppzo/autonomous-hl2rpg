local PLUGIN = PLUGIN

PLUGIN.stored = PLUGIN.stored or {}

function PLUGIN:DatabaseConnected()
	local query = mysql:Create("anon_ids")
		query:Create("steamid", "VARCHAR(20) NOT NULL")
		query:Create("anonid", "TEXT NOT NULL")
		query:PrimaryKey("steamid")
	query:Execute()
end

function PLUGIN:CheckPassword(steamID64)
	if !self.stored[steamID64] then
		local query = mysql:Select("anon_ids")
			query:Select("anonid")
			query:Where("steamid", steamID64)
			query:Callback(function(result)
				if (istable(result) and #result > 0) then
					self.stored[steamID64] = result[1].anonid
				else
					self.stored[steamID64] = GenerateAnonID64(steamID64)

					local query = mysql:Insert("anon_ids")
						query:Insert("steamid", tostring(steamID64))
						query:Insert("anonid", self.stored[steamID64])
					query:Execute()
				end
			end)
		query:Execute()
	end
end

function PLUGIN:PlayerInitialSpawn(client)
	local steamID = client:SteamID64()

	if self.stored[steamID] then
		client:SetNetVar("AnonID", self.stored[steamID])
	else
		client:SetNetVar("AnonID", GenerateAnonID64(steamID))
	end

	timer.Simple(5, function()
		if IsValid(client) then
			self:SendDeanonData(client)
		end
	end)
end

function PLUGIN:PrePlayerLoadedCharacter(client, character, oldcharacter)
	if CAMI.PlayerHasAccess(client, "DEANONYMOUS", nil) and !self.deanoners[client] then
		self.deanoners[client] = true

		self:SendAllDeanonData(client)
	end
end

local function CanRequireModule(name)
	if file.Exists("includes/modules/"..name..".lua", "LUA") then
		return true
	end

	local files = file.Find("lua/bin/gmsv_"..name.."_*.dll", "GAME")

	return files and #files > 0
end

local function TryRequireModule(name)
	if !CanRequireModule(name) then
		return false
	end

	return pcall(require, name)
end

local ainfoAvailable = TryRequireModule("ainfo")

if ainfoAvailable and PLUGIN.AllowAllConnections then
	ainfo.AllowAllConnections()

	ErrorNoHalt("[Anonymous System] Server launched in offline mode (AllowAllConnections = true). Non-Steam and multi-run clients are now allowed!")
end

local cache_steamid = {}
function PLUGIN:STATUS_PLAYERINFO(client, players)
	local ourinfo = {}

	for k, v in pairs(players) do
		if !cache_steamid[v.steamid] then
			cache_steamid[v.steamid] = util.SteamIDTo64(v.steamid)
		end
		
		local name = "Anon"
		local foundPlayer = player.GetBySteamID64(util.SteamIDTo64(v.steamid))

		if foundPlayer and foundPlayer:GetCharacter() then
			name = foundPlayer:GetName()
		end

		v.name = name
		v.steamid = self.stored[cache_steamid[v.steamid]] or "BOT"

		ourinfo[#ourinfo + 1] = v
	end

	return ourinfo
end

function PLUGIN:A2S_PLAYER(ip, port, info)
	local ourinfo = {}

	for k, v in ipairs(player.GetAll()) do
		local char = v:GetCharacter()

		local data = {
			name = char and char:GetName() or "Anon",
			score = v:Frags(),
			time = v:TimeConnected()
		}

		ourinfo[#ourinfo + 1] = data
	end

	return ourinfo
end

function PLUGIN:A2S_INFO(ip, port, info) 
	info.gamemode = "ixhl2rp"
	info.tags = " gm:ixhl2rp gmc:rp loc:ru"

	return info 
end

if !ainfoAvailable then
	if !PLUGIN.missingModuleWarned then
		ErrorNoHalt("[Anonymous System] Module not found, anonymous system will be disabled!")
		PLUGIN.missingModuleWarned = true
	end

	local PLAYER = FindMetaTable("Player")

	function PLAYER:GetAnonID()
		return self:SteamID()
	end

	function PLAYER:AnonSteamName()
		return self:SteamName()
	end

	function PLAYER:AnonSteamID()
		return self:SteamID()
	end

	function PLAYER:AnonSteamID64()
		return self:SteamID64()
	end
end
