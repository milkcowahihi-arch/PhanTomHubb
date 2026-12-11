-- Phantom Hub : Blox Fruits | Jitter-Free RealKid/Banana-Grade Single-File Luau
-- Fixes: (1) Smooth hover + tween-dedup (no jitter), (2) Full physics/CanCollide restore on toggle-off,
--        (3) Live Hop Server popup menu, (4) Quest/Island/Anti-Sea-Dive & dead-code cleanup.
-- Toggle: Circular Orca button + LeftCtrl / RightCtrl

if _G.PhantomHubLoaded then
    if _G.PhantomHubToggle then _G.PhantomHubToggle(true) end
    return
end
_G.PhantomHubLoaded = true

local P = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TS = game:GetService("TweenService")
local HS = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local RunS = game:GetService("RunService")
local VU = game:GetService("VirtualUser")
local VIM = game:GetService("VirtualInputManager")
local TpS = game:GetService("TeleportService")
local LP = P.LocalPlayer

local Sea1 = game.PlaceId == 2753915549
local Sea2 = game.PlaceId == 4442272183
local Sea3 = game.PlaceId == 7449423635

--// Config & Persistence
local CFG_FILE = "PhantomHub_BF.json"
local Cfg = _G.PhantomConfig or {
    anti_ban_hop = false, auto_farm = false, accept_quests = true, fast_attack = true,
    fast_attack_players = true, bring_mobs = true, bring_mob_max = "6", bring_mob_mode = "400",
    auto_buso = true, choose_weapon = "Sword", farm_height = 30, choose_farm_target = "Level",
    tween_speed = 300, auto_destroy_lava = true, auto_load_script = true,
    stop_chalice_fist = true, panic_mode = true, anti_afk = true,
    remove_hit_vfx = true, remove_death_vfx = true, walk_on_water = true,
    language = "Tiếng Việt", choose_team = "Marines", aim_mode = "In Circle", aim_radius = 150,
    pvp_speed = 100, jump_power = 50, skill_delay = 100, hold_z = 10, hold_x = 10, hold_c = 10, hold_v = 10, hold_f = 10,
    choose_skills = "Z, X, C, V", skill_weapon = "Blox Fruit", choose_boss = "Stone",
    farm_around_range = 500, chest_limit_hop = 45, mastery_health = 30, sword_mastery_target = 600,
    stats_value = 1, fighting_style = "Electric Claw", select_chip = "Flame",
    choose_boats = "MarineGrandBrigade", boat_speed = "220", choose_sea_level = "Lv 1",
    choose_sea_event = "All", dmg_switch_segment = 60000, azure_ember_trade = 1,
    ping_mode = "Không ping", fruit_rarity_alert = "Mythical Only",
    auto_random_bones = false, auto_buy_random_fruit = false, store_fruits = true, esp_fruits = true,
    auto_dodge_skill = true, use_skill_kill_player = true, account_profile_alert = false,
    auto_spawn_prehistoric = true, prehistoric_attack_method = "Kill Aura", patching_mode = "Safe",
    select_island = "Castle on the Sea", logo_url = "", auto_open_hop_menu = false
}
_G.PhantomConfig = Cfg

local function saveCfg()
    if writefile then pcall(function() writefile(CFG_FILE, HS:JSONEncode(Cfg)) end) end
end
if readfile and isfile and isfile(CFG_FILE) then
    pcall(function()
        for k, v in pairs(HS:JSONDecode(readfile(CFG_FILE))) do Cfg[k] = v end
    end)
end

--// Core Helpers
local req = (syn and syn.request) or http_request or request or (fluxus and fluxus.request)
local startTick, lastRemote = tick(), 0
local visitedServers = { [game.JobId] = true }
local activeTween, lastTweenGoal = nil, nil
local wasFarming = false

local function char() return LP.Character end
local function hrp() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = char() return c and c:FindFirstChildOfClass("Humanoid") end

local function commF(...)
    local now = tick()
    if now - lastRemote < 0.09 then task.wait(0.09 - (now - lastRemote)) end
    lastRemote = tick()
    local rem = RS:FindFirstChild("Remotes") and RS.Remotes:FindFirstChild("CommF_")
    if not rem then return nil end
    local args = { ... }
    local ok, res = pcall(function() return rem:InvokeServer(table.unpack(args)) end)
    return ok and res or nil
end

local function hasRareDrop()
    if not Cfg.stop_chalice_fist then return false end
    local function chk(c) return c and (c:FindFirstChild("God's Chalice") or c:FindFirstChild("Fist of Darkness")) end
    return chk(LP.Backpack) or chk(char())
end

local function isFarmingActive()
    return Cfg.auto_farm or Cfg.auto_farm_nearest or Cfg.auto_farm_boss or Cfg.auto_collect_chest
        or Cfg.auto_travel or Cfg.auto_elite_quest or Cfg.auto_materials or Cfg.auto_tween_fruits
        or Cfg.auto_collect_berry or Cfg.tp_choose_player
end

local function notify(msg)
    if Cfg.disable_notify then return end
    if _G.PhantomNotify then _G.PhantomNotify(msg) end
end

--// Jitter-Free Tween + Clean Physics Restore
local function restoreCharacterPhysics()
    local c, r, h = char(), hrp(), hum()
    if r then
        if r:FindFirstChild("PhantomBV") then r.PhantomBV:Destroy() end
        r.AssemblyLinearVelocity = Vector3.zero
        r.AssemblyAngularVelocity = Vector3.zero
    end
    if h then
        h.PlatformStand = false
        h.Sit = false
        h.AutoRotate = true
    end
    if c and not Cfg.noclip then
        for _, partName in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso", "LowerTorso" }) do
            local p = c:FindFirstChild(partName)
            if p and p:IsA("BasePart") then p.CanCollide = true end
        end
    end
end

local function stopTween()
    if activeTween then pcall(function() activeTween:Cancel() end) activeTween = nil end
    lastTweenGoal = nil
    restoreCharacterPhysics()
end

local function lockHover(r, h)
    if not r or not h then return end
    h.Sit = false
    h.PlatformStand = false
    local bv = r:FindFirstChild("PhantomBV")
    if not bv then
        bv = Instance.new("BodyVelocity")
        bv.Name = "PhantomBV"
        bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bv.Velocity = Vector3.zero
        bv.Parent = r
    end
    r.AssemblyLinearVelocity = Vector3.zero
    r.AssemblyAngularVelocity = Vector3.zero
end

local function tweenTo(targetCF, allowLowY)
    local r, h = hrp(), hum()
    if not r or not h or not targetCF then return end
    local pos = targetCF.Position
    if (not allowLowY) and pos.Y < 10 then
        targetCF = CFrame.new(pos.X, 18, pos.Z)
        pos = targetCF.Position
    end
    lockHover(r, h)
    local dist = (r.Position - pos).Magnitude
    -- Smooth hover without cancelling/restarting tween every tick (eliminates jitter)
    if dist <= 16 then
        if activeTween then pcall(function() activeTween:Cancel() end) activeTween = nil end
        lastTweenGoal = nil
        r.CFrame = CFrame.new(pos)
        return
    end
    if Cfg.instant_tp and dist < 2500 then
        if activeTween then pcall(function() activeTween:Cancel() end) activeTween = nil end
        r.CFrame = targetCF
        return
    end
    if activeTween and activeTween.PlaybackState == Enum.PlaybackState.Playing and lastTweenGoal and (lastTweenGoal - pos).Magnitude < 12 then
        return
    end
    if activeTween then pcall(function() activeTween:Cancel() end) end
    lastTweenGoal = pos
    local spd = math.clamp(tonumber(Cfg.tween_speed) or 300, 100, 500)
    local dur = math.max(dist / spd, 0.08)
    activeTween = TS:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
    activeTween:Play()
end

--// Quest & Island Database
local ISLANDS = {
    ["Port Town"] = CFrame.new(-290, 44, 5368),
    ["Hydra Island"] = CFrame.new(5749, 611, -276),
    ["Great Tree"] = CFrame.new(2681, 1682, -7190),
    ["Floating Turtle"] = CFrame.new(-13274, 531, -7579),
    ["Castle on the Sea"] = CFrame.new(-5075, 314, -3150),
    ["Haunted Castle"] = CFrame.new(-9515, 164, 5786),
    ["Sea of Treats"] = CFrame.new(-2077, 38, -12119),
    ["Tiki Outpost"] = CFrame.new(-16218, 9, 445),
}

local function getLevelQuest()
    local d = LP:FindFirstChild("Data")
    local lvl = d and d:FindFirstChild("Level") and d.Level.Value or 1
    if Sea1 then
        if lvl < 10 then return "BanditQuest1", 1, "Bandit", CFrame.new(1059, 17, 1545), CFrame.new(1145, 17, 1634)
        elseif lvl < 15 then return "JungleQuest", 1, "Monkey", CFrame.new(-1598, 37, 153), CFrame.new(-1448, 67, 11)
        elseif lvl < 30 then return "JungleQuest", 2, "Gorilla", CFrame.new(-1598, 37, 153), CFrame.new(-1129, 40, -525)
        elseif lvl < 40 then return "BuggyQuest1", 1, "Pirate", CFrame.new(-1141, 5, 3831), CFrame.new(-1103, 14, 3896)
        elseif lvl < 60 then return "BuggyQuest1", 2, "Brute", CFrame.new(-1141, 5, 3831), CFrame.new(-1140, 15, 4322)
        elseif lvl < 75 then return "DesertQuest", 1, "Desert Bandit", CFrame.new(894, 7, 4390), CFrame.new(924, 7, 4481)
        elseif lvl < 90 then return "DesertQuest", 2, "Desert Officer", CFrame.new(894, 7, 4390), CFrame.new(1608, 9, 4371)
        elseif lvl < 100 then return "SnowQuest", 1, "Snow Bandit", CFrame.new(1389, 88, -1298), CFrame.new(1354, 88, -1393)
        elseif lvl < 120 then return "SnowQuest", 2, "Snowman", CFrame.new(1389, 88, -1298), CFrame.new(1201, 144, -1550)
        elseif lvl < 150 then return "MarineQuest2", 1, "Chief Petty Officer", CFrame.new(-5039, 28, 4324), CFrame.new(-4881, 23, 4273)
        elseif lvl < 175 then return "SkyQuest", 1, "Sky Bandit", CFrame.new(-4839, 718, -2619), CFrame.new(-4953, 296, -2899)
        elseif lvl < 190 then return "SkyQuest", 2, "Dark Master", CFrame.new(-4839, 718, -2619), CFrame.new(-5259, 391, -2229)
        elseif lvl < 250 then return "PrisonerQuest", 1, "Prisoner", CFrame.new(5308, 2, 475), CFrame.new(5098, 2, 474)
        elseif lvl < 300 then return "ColosseumQuest", 1, "Toga Warrior", CFrame.new(-1580, 7, -2986), CFrame.new(-1820, 51, -2740)
        elseif lvl < 375 then return "MagmaQuest", 1, "Military Soldier", CFrame.new(-5313, 12, 8515), CFrame.new(-5411, 12, 8454)
        elseif lvl < 450 then return "FishmanQuest", 1, "Fishman Warrior", CFrame.new(61122, 19, 1569), CFrame.new(60878, 19, 1543)
        elseif lvl < 525 then return "SkyExp1Quest", 1, "God's Guard", CFrame.new(-4721, 844, -1949), CFrame.new(-4710, 845, -1927)
        elseif lvl < 625 then return "SkyExp2Quest", 1, "Royal Squad", CFrame.new(-7906, 5634, -1411), CFrame.new(-7624, 5637, -1465)
        else return "FountainQuest", 1, "Galley Pirate", CFrame.new(5259, 38, 4050), CFrame.new(5551, 78, 3930) end
    elseif Sea2 then
        if lvl < 725 then return "Area1Quest", 1, "Raider", CFrame.new(-429, 73, 1836), CFrame.new(-728, 53, 2345)
        elseif lvl < 775 then return "Area1Quest", 2, "Mercenary", CFrame.new(-429, 73, 1836), CFrame.new(-1004, 80, 1497)
        elseif lvl < 875 then return "Area2Quest", 1, "Swan Pirate", CFrame.new(638, 73, 918), CFrame.new(1068, 137, 1322)
        elseif lvl < 950 then return "Area2Quest", 2, "Factory Staff", CFrame.new(632, 73, 918), CFrame.new(73, 81, -27)
        elseif lvl < 1000 then return "ZombieQuest", 1, "Zombie", CFrame.new(-5497, 48, -795), CFrame.new(-5657, 79, -928)
        elseif lvl < 1100 then return "SnowMountainQuest", 1, "Snow Trooper", CFrame.new(609, 401, -5372), CFrame.new(549, 427, -5563)
        elseif lvl < 1175 then return "IceSideQuest", 1, "Lab Subordinate", CFrame.new(-6064, 16, -4902), CFrame.new(-5707, 16, -4513)
        elseif lvl < 1250 then return "FireSideQuest", 1, "Magma Ninja", CFrame.new(-5428, 16, -5299), CFrame.new(-5449, 76, -5808)
        elseif lvl < 1350 then return "ShipQuest1", 1, "Ship Deckhand", CFrame.new(1037, 125, 32911), CFrame.new(1212, 150, 33059)
        elseif lvl < 1425 then return "FrostQuest", 1, "Arctic Warrior", CFrame.new(5667, 27, -6486), CFrame.new(5966, 62, -6179)
        else return "ForgottenQuest", 1, "Sea Soldier", CFrame.new(-3054, 237, -10142), CFrame.new(-3028, 65, -9775) end
    else
        if lvl < 1575 then return "PiratePortQuest", 1, "Pirate Millionaire", CFrame.new(-450, 108, 5950), CFrame.new(-245, 47, 5584)
        elseif lvl < 1650 then return "AmazonQuest", 1, "Dragon Crew Warrior", CFrame.new(5832, 51, -1101), CFrame.new(6141, 51, -1340)
        elseif lvl < 1775 then return "AmazonQuest2", 1, "Female Islander", CFrame.new(5446, 601, 749), CFrame.new(4685, 735, 815)
        elseif lvl < 1825 then return "MarineTreeIsland", 1, "Marine Commodore", CFrame.new(2180, 29, -6737), CFrame.new(2286, 73, -7158)
        elseif lvl < 1900 then return "DeepForestIsland3", 1, "Fishman Raider", CFrame.new(-10581, 331, -8761), CFrame.new(-10407, 331, -8368)
        elseif lvl < 1975 then return "DeepForestIsland", 1, "Forest Pirate", CFrame.new(-13234, 332, -7625), CFrame.new(-13274, 332, -7769)
        elseif lvl < 2075 then return "HauntedQuest1", 1, "Reborn Skeleton", CFrame.new(-9479, 142, 5566), CFrame.new(-8763, 165, 6159)
        elseif lvl < 2200 then return "NutsIslandQuest", 1, "Peanut Scout", CFrame.new(-2104, 38, -10194), CFrame.new(-2143, 47, -10029)
        elseif lvl < 2300 then return "IceCreamIslandQuest", 1, "Ice Cream Chef", CFrame.new(-820, 66, -10965), CFrame.new(-872, 65, -10919)
        elseif lvl < 2450 then return "CakeQuest1", 1, "Cookie Crafter", CFrame.new(-2021, 38, -12028), CFrame.new(-2374, 38, -12125)
        elseif lvl < 2550 then return "ChocQuest1", 1, "Cocoa Warrior", CFrame.new(233, 25, -12201), CFrame.new(-21, 80, -12352)
        else return "TikiQuest1", 1, "Isle Outlaw", CFrame.new(-16547, 61, -173), CFrame.new(-16442, 116, -264) end
    end
end

local function findEnemySpawnCF(mobPrefix)
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local spawns = wo and wo:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            if sp.Name:find(mobPrefix, 1, true) then return sp.CFrame end
        end
    end
    return nil
end

local function ensureQuest(qName, qLvl, qPos, mobName)
    if not Cfg.accept_quests or not qName then return true end
    local main = LP.PlayerGui:FindFirstChild("Main")
    local qGui = main and main:FindFirstChild("Quest")
    if qGui and qGui.Visible then
        local title = qGui:FindFirstChild("Container") and qGui.Container:FindFirstChild("QuestTitle")
            and qGui.Container.QuestTitle:FindFirstChild("Title")
        if title and mobName and title.Text:find(mobName, 1, true) then return true end
        commF("AbandonQuest")
    end
    if qPos and hrp() and (hrp().Position - qPos.Position).Magnitude > 18 then
        tweenTo(qPos)
        return false
    end
    commF("StartQuest", qName, qLvl)
    return true
end

--// Server Hop Engine + Live Server List
local function fetchServers(cursor)
    local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s"):format(
        game.PlaceId, cursor and ("&cursor=" .. tostring(cursor)) or ""
    )
    local raw
    if req then
        local ok, r = pcall(function() return req({ Url = url, Method = "GET" }) end)
        if ok and r and r.Body then raw = r.Body end
    else
        local ok, r = pcall(function() return game:HttpGet(url) end)
        if ok then raw = r end
    end
    if not raw then return nil end
    local ok, data = pcall(function() return HS:JSONDecode(raw) end)
    return ok and data or nil
end

local function getServerCandidates()
    local list, cursor = {}, nil
    for _ = 1, 2 do
        local page = fetchServers(cursor)
        if not page or not page.data then break end
        for _, s in ipairs(page.data) do
            if s.id and not visitedServers[s.id] and tonumber(s.playing or 0) < tonumber(s.maxPlayers or 12) then
                table.insert(list, s)
            end
        end
        cursor = page.nextPageCursor
        if not cursor or #list >= 30 then break end
    end
    return list
end

local function hopServer(mode)
    notify("Đang quét server (" .. mode .. ")...")
    local candidates = getServerCandidates()
    if #candidates == 0 then
        visitedServers = { [game.JobId] = true }
        return notify("Không tìm thấy server trống, thử lại!")
    end
    if mode == "lowest_player" then
        table.sort(candidates, function(a, b) return (a.playing or 99) < (b.playing or 99) end)
    elseif mode == "lowest_ping" then
        table.sort(candidates, function(a, b) return (a.ping or 9999) < (b.ping or 9999) end)
    else
        candidates[1] = candidates[math.random(1, #candidates)]
    end
    local target = candidates[1]
    visitedServers[target.id] = true
    if Cfg.auto_load_script and queue_on_teleport and _G.PhantomSource then pcall(queue_on_teleport, _G.PhantomSource) end
    notify(("Hop: %d/%d | Ping %dms"):format(target.playing or 0, target.maxPlayers or 12, target.ping or 0))
    TpS:TeleportToPlaceInstance(game.PlaceId, target.id, LP)
end

--// Combat & Equip
local function equipByType(wantType)
    local c, bp, h = char(), LP.Backpack, hum()
    if not c or not bp or not h then return end
    for _, t in ipairs(c:GetChildren()) do
        if t:IsA("Tool") and (t.ToolTip == wantType or t.Name == wantType) then return t end
    end
    for _, t in ipairs(bp:GetChildren()) do
        if t:IsA("Tool") and (t.ToolTip == wantType or t.Name == wantType) then
            pcall(function() h:EquipTool(t) end)
            return t
        end
    end
end

local function doFastAttack(targets)
    local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
    local regAtk = net and net:FindFirstChild("RE/RegisterAttack")
    local regHit = net and net:FindFirstChild("RE/RegisterHit")
    if regAtk and regHit and #targets > 0 then
        pcall(function()
            regAtk:FireServer(0)
            local hits = {}
            for _, m in ipairs(targets) do
                local p = m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Head")
                if p then table.insert(hits, { m, p }) end
            end
            if #hits > 0 then regHit:FireServer(hits[1][2], hits) end
        end)
    else
        pcall(function() VU:CaptureController(); VU:ClickButton1(Vector2.new(960, 540)) end)
    end
end

--// Actions Registry
local CODES = {
    "KITT_RESET","Sub2CaptainMaui","SUB2GAMERROBOT_RESET1","kittgaming","Sub2Fer999","Enyu_is_Pro",
    "Magicbus","JCWK","Starcodeheo","Bluxxy","fudd10_v2","SUB2GAMERROBOT_EXP1","Sub2NoobMaster123",
    "Sub2UncleKizaru","Sub2Daigrock","Axiore","TantaiGaming","StrawHatMaine","Sub2OfficialNoobie",
    "Fudd10","Bignews","TheGreatAce","SECRET_ADMIN","EARN_FRUITS","FIGHT4FRUIT","NOEXPLOIT",
    "ADMINFIGHT","CHANDLER","GIFTING_HOURS","ADMINHACKED","NOMOREHACK","BANEXPLOIT"
}

local openHopMenu -- forward decl
local Actions = {
    copy_discord = function() if setclipboard then setclipboard("https://discord.gg/phantomhub") end notify("Đã copy link Discord!") end,
    rejoin_server = function() TpS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end,
    random_hop = function() hopServer("random") end,
    lowest_player_hop = function() hopServer("lowest_player") end,
    lowest_ping_hop = function() hopServer("lowest_ping") end,
    open_hop_menu = function() if openHopMenu then openHopMenu(true) end end,
    join_job_id = function() if Cfg.job_id and #Cfg.job_id > 8 then TpS:TeleportToPlaceInstance(game.PlaceId, Cfg.job_id, LP) end end,
    redeem_all_codes = function()
        local rem = RS:FindFirstChild("Remotes") and RS.Remotes:FindFirstChild("Redeem")
        if not rem then return end
        for _, code in ipairs(CODES) do pcall(function() rem:InvokeServer(code) end) task.wait(0.08) end
        notify("Đã nhập toàn bộ Code!")
    end,
    join_team = function() commF("SetTeam", Cfg.choose_team or "Marines") end,
    low_cpu = function()
        for _, v in ipairs(workspace:GetDescendants()) do
            if v:IsA("BasePart") then v.Material = Enum.Material.Plastic; v.Reflectance = 0
            elseif v:IsA("ParticleEmitter") or v:IsA("Trail") then v.Enabled = false end
        end
        notify("Đã bật Low CPU!")
    end,
    remove_sky_fog = function()
        local l = game:GetService("Lighting"); l.FogEnd = 1e6
        for _, v in ipairs(l:GetChildren()) do if v:IsA("Atmosphere") or v:IsA("BloomEffect") then v.Enabled = false end end
        notify("Đã xóa sương mù!")
    end,
    copy_config = function() if setclipboard then setclipboard(HS:JSONEncode(Cfg)) end notify("Đã copy Config JSON!") end,
    reset_config = function() if delfile and isfile and isfile(CFG_FILE) then delfile(CFG_FILE) end notify("Đã reset Config!") end,
    open_fruit_shop = function()
        local ui = LP.PlayerGui:FindFirstChild("Main")
        if ui and ui:FindFirstChild("FruitShop") then ui.FruitShop.Visible = true else commF("GetFruits") end
    end,
    random_fruits = function() commF("Cousin", "Buy") end,
    buy_chip_beli = function() commF("RaidsNpc", "Select", Cfg.select_chip or "Flame") end,
    buy_refund_stat = function() commF("BlackbeardReward", "Refund", "2") end,
    buy_reroll_race = function() commF("BlackbeardReward", "Reroll", "2") end,
    buy_ghoul_race = function() commF("Ectoplasm", "BuyCheck", 4); commF("Ectoplasm", "Change", 4) end,
    buy_cyborg_race = function() commF("CyborgTrainer", "Buy") end,
    buy_skyjump = function() commF("BuyHaki", "Geppo") end,
    buy_buso = function() commF("BuyHaki", "Buso") end,
    buy_obs = function() commF("KenTalk", "Buy") end,
    buy_soru = function() commF("BuyHaki", "Soru") end,
    buy_buso_recipes = function() commF("ColorsDealer", "1") end,
    buy_frag_spy = function() commF("InfoLeviathan", "2") end,
    talk_with_stone = function() commF("gravestoneEvent", 2) end,
    talk_kitsune_statue = function() commF("KitsuneStatuePray") end,
    trade_items_azure = function() commF("KitsuneStatuePray") end,
    craft_dragonheart = function() commF("CraftItem", "Craft", "Dragonheart") end,
    craft_dragonstorm = function() commF("CraftItem", "Craft", "Dragonstorm") end,
    craft_volcanic_magnet = function() commF("CraftItem", "Craft", "Volcanic Magnet") end,
    tp_sea1 = function() commF("TravelMain") end,
    tp_sea2 = function() commF("TravelDressrosa") end,
    tp_sea3 = function() commF("TravelZou") end,
    tp_dungeons = function() commF("Dungeon", "Teleport") end,
    refresh_players = function()
        local names = {}
        for _, p in ipairs(P:GetPlayers()) do if p ~= LP then table.insert(names, p.Name) end end
        if #names == 0 then names = { "None" } end
        Cfg.choose_pvp_player = names[1]
        notify("Đã làm mới danh sách (" .. #names .. " người chơi)")
    end,
    send_report_now = function()
        if not req or not Cfg.webhook_url or #Cfg.webhook_url < 20 then return notify("Chưa nhập Webhook URL!") end
        local d = LP:FindFirstChild("Data")
        local lvl = d and d:FindFirstChild("Level") and d.Level.Value or 0
        local beli = d and d:FindFirstChild("Beli") and d.Beli.Value or 0
        local frags = d and d:FindFirstChild("Fragments") and d.Fragments.Value or 0
        pcall(function()
            req({
                Url = Cfg.webhook_url, Method = "POST", Headers = { ["Content-Type"] = "application/json" },
                Body = HS:JSONEncode({
                    content = Cfg.ping_mode == "Ping @everyone" and "@everyone" or (Cfg.ping_mode == "Ping User ID" and ("<@" .. (Cfg.discord_user_id or "") .. ">") or ""),
                    embeds = {{ title = "Phantom Hub | Account Report", color = 14431557, description = ("**Player:** %s\n**Level:** %d | **Beli:** %d | **Fragments:** %d"):format(LP.Name, lvl, beli, frags) }}
                })
            })
        end)
        notify("Đã gửi Webhook!")
    end,
}
for k, v in pairs({
    buy_cutlass="Cutlass", buy_katana="Katana", buy_iron_mace="Iron Mace", buy_dual_katana="Dual Katana",
    buy_triple_katana="Triple Katana", buy_pipe="Pipe", buy_dual_headed="Dual-Headed Blade", buy_bisento="Bisento",
    buy_soul_cane="Soul Cane", buy_pole_v2="Pole (2nd Form)", buy_slingshot="Slingshot", buy_musket="Musket",
    buy_flintlock="Flintlock", buy_refined_slingshot="Refined Slingshot", buy_dual_flintlock="Dual Flintlock",
    buy_cannon="Cannon", buy_kabucha="Kabucha", buy_bizarre_rifle="Bizarre Rifle"
}) do Actions[k] = function() commF("BuyItem", v) end end

--// Compact 20-Tab Schema
local function I(text, id) return { t = "info", text = text, id = id } end
local function B(id, label, sub) return { t = "btn", id = id, label = label, sub = sub } end
local function T(id, label, sub) return { t = "tgl", id = id, label = label, sub = sub } end
local function D(id, label, opts) return { t = "drp", id = id, label = label, opts = opts } end
local function S(id, label, mn, mx, st) return { t = "sld", id = id, label = label, min = mn, max = mx, step = st or 1 } end
local function X(id, label, ph) return { t = "inp", id = id, label = label, ph = ph } end

local TABS = {
    { id = "discord", name = "Discord", sec = {
        { title = "Phantom Hub | Community", items = { I("Join our discord community to receive information about the next update"), B("copy_discord", "Copy Link Discord") }},
        { title = "Checking Farm", items = { { t = "chk", id = "checking_farm_box" } }}
    }},
    { id = "server", name = "Server", sec = {
        { title = "Chức Năng Server", items = {
            I("Server Uptime\n00h 00m 00s", "srv_uptime"), I("Time in Server\n00h 00m 00s", "srv_session"),
            I("Place ID\n" .. tostring(game.PlaceId)), X("job_id", "JobID", "Nhập JobID..."), B("join_job_id", "Join JobID", "Vào server theo JobID")
        }},
        { title = "Chuyển Server", items = {
            B("open_hop_menu", "Open Menu Hop Server", "Mở bảng chọn Server Hop trực tiếp"),
            T("anti_ban_hop", "Anti-Ban Server Hop", "Tự động đổi server mỗi 30 phút"),
            B("rejoin_server", "Rejoin Server", "Vào lại server hiện tại"),
            B("random_hop", "Random Server Hop", "Chuyển server công khai ngẫu nhiên"),
            B("lowest_player_hop", "Lowest Player Server", "Chuyển server ít người chơi nhất"),
            B("lowest_ping_hop", "Lowest Ping Server", "Tìm server ping thấp nhất")
        }}
    }},
    { id = "shop", name = "Shop", sec = {
        { title = "Melee", items = { D("fighting_style", "Chọn Fighting Style", {"Electric Claw","Dragon Talon","Godhuman","Sharkman Karate","Superhuman","Death Step"}), T("auto_buy_style", "Auto Buy Fighting Style", "Tự động mua style đã chọn") }},
        { title = "Sword", items = {
            B("buy_cutlass","Cutlass [ 1,000 Beli ]"), B("buy_katana","Katana [ 1,000 Beli ]"), B("buy_iron_mace","Iron Mace [ 25,000 Beli ]"),
            B("buy_dual_katana","Dual Katana [ 12,000 Beli ]"), B("buy_triple_katana","Triple Katana [ 60,000 Beli ]"), B("buy_pipe","Pipe [ 100,000 Beli ]"),
            B("buy_dual_headed","Dual-Headed Blade [ 400,000 Beli ]"), B("buy_bisento","Bisento [ 1,200,000 Beli ]"), B("buy_soul_cane","Soul Cane [ 750,000 Beli ]"), B("buy_pole_v2","Pole v.2 [ 5,000 Fragments ]")
        }},
        { title = "Gun", items = {
            B("buy_slingshot","Slingshot [ 5,000 Beli ]"), B("buy_musket","Musket [ 8,000 Beli ]"), B("buy_flintlock","Flintlock [ 10,500 Beli ]"),
            B("buy_refined_slingshot","Refined Slingshot [ 30,000 Beli ]"), B("buy_dual_flintlock","Dual Flintlock [ 65,000 Beli ]"), B("buy_cannon","Cannon [ 100,000 Beli ]"),
            B("buy_kabucha","Kabucha [ 1,500 Fragments ]"), B("buy_bizarre_rifle","Bizarre Rifle [ 250 Ectoplasm ]")
        }},
        { title = "Abilities Shop", items = { B("buy_skyjump","Skyjump [ 10,000 Beli ]"), B("buy_buso","Buso Haki [ 25,000 Beli ]"), B("buy_obs","Observation Haki [ 750,000 Beli ]"), B("buy_soru","Soru [ 100,000 Beli ]") }},
        { title = "Misc Shop", items = { B("buy_refund_stat","Buy Refund Stat [ 2,500 Fragments ]"), B("buy_reroll_race","Buy Reroll Race [ 3,000 Fragments ]"), B("buy_ghoul_race","Buy Ghoul Race"), B("buy_cyborg_race","Buy Cyborg Race [ 2,500 Fragments ]"), T("buy_drago_race","Buy Drago Race","Đổi tộc Tây (Rồng)") }}
    }},
    { id = "farm", name = "Farm", sec = {
        { title = "Weapon & Position", items = { D("choose_weapon", "Choose Weapon", {"Melee","Sword","Blox Fruit","Gun"}), S("farm_height", "Độ cao Farm (Melee/Sword)", 10, 60, 1) }},
        { title = "Farm", items = {
            D("choose_farm_target", "Choose Farm Target", {"Level","Bones","Cake Prince","Tyrant of the Skies"}),
            T("auto_farm", "Auto Farm", "Tự động farm mục tiêu đã chọn"),
            T("accept_quests", "Accept Quests", "Tự động nhận nhiệm vụ phù hợp Level/Target"),
            T("ignore_cake_prince", "Ignore Cake Prince", "Bỏ qua Cake Prince khi farm"),
            T("farm_tyrant_monster", "Farm Tyrant + Monster", "Farm Quái Và Đánh Boss"),
            T("break_bottle_boss", "Break the Bottle and Summon Boss", "Phá Bình Triệu Hồi Boss"),
            T("use_skull_guitar_bottles", "Use Skull Guitar for Bottles", "Dùng Skull Guitar phá bình")
        }},
        { title = "Boss Farm", items = {
            D("choose_boss", "Choose Boss", {"Stone","Island Empress","Kilo Admiral","Captain Elephant","Beautiful Pirate","Longma"}),
            T("auto_accept_boss_quest", "Auto Accept Quest", "Nhận nhiệm vụ Boss trước khi đánh"),
            T("auto_farm_boss", "Auto Farm Boss", "Dịch chuyển và tiêu diệt Boss"),
            T("hop_after_boss", "Hop After Boss", "Đổi server sau khi đánh xong Boss")
        }},
        { title = "Miscellanea / Quest", items = {
            S("farm_around_range", "Farm Around Range", 100, 2000, 50), T("auto_farm_nearest", "Auto Farm Nearest", "Farm Xung Quanh"),
            T("auto_pirate_raid", "Auto Pirate Raid", "Auto Đánh Hải Tặc"),
            D("choose_material", "Choose Material", {"Demonic Wisp","Vampire Fang","Conjured Cocoa","Dragon Scale","Mini Tusk"}),
            T("auto_materials", "Auto Materials", "Farm Nguyên Liệu"), T("auto_collect_berry", "Auto Collect Berry", "Thu thập Berry"),
            T("auto_collect_chest", "Auto Collect Chest", "Nhặt Rương trong map"), S("chest_limit_hop", "Chest Limit to Hop", 5, 60, 1),
            T("auto_hop_chest", "Auto Hop Server", "Đổi Server khi đủ số rương")
        }},
        { title = "Miscellanea / Mastery", items = {
            S("mastery_health", "Choose Health Percent", 10, 90, 5), T("auto_mastery_fruits", "Auto Mastery Fruits", "Cày thông thạo trái"),
            T("auto_mastery_gun", "Auto Mastery Gun", "Cày thông thạo súng"), S("sword_mastery_target", "Sword Mastery Target", 100, 600, 25),
            T("auto_mastery_all_sword", "Auto Mastery All Sword", "Cày thông thạo tất cả kiếm")
        }},
        { title = "Instinct / Observation", items = { T("auto_farm_obs", "Auto Farm Observation", "Farm haki quan sát"), T("auto_farm_obs_hop", "Auto Farm Observation Hop", "Đổi server khi hết né") }}
    }},
    { id = "hop_farm", name = "Hop Farm", sec = {{ title = "Hop Farm", items = { B("open_hop_menu", "Open Menu Hop Farm", "Mở Menu Hop Server"), T("auto_open_hop_menu", "Auto Open Menu Hop Farm", "Tự mở Menu Hop Server khi vào game") }}}},
    { id = "auto_level_3000", name = "Auto Level 3000", sec = {{ title = "Secret Quest Sea 1", items = { T("auto_secret_quest", "Auto Secret Quest", "Hỗ trợ nhiệm vụ bí mật 39/39"), T("auto_hop_secret", "Auto Hop Secret Hint", "Tìm quest hint chưa xong") }}}},
    { id = "quest_item", name = "Quest And Item", sec = {
        { title = "General", items = { T("auto_citizen", "Auto Citizen Quest"), T("auto_dummy", "Auto Training Dummy") }},
        { title = "Generals Quests / Items", items = {
            T("auto_unlocked_puzzle", "Auto Unlocked Puzzle"), T("auto_spawn_rip", "Auto Spawn Rip Indra"),
            T("auto_soul_reaper", "Auto Soul Reaper [Fully]"), T("auto_random_bones", "Auto Random Bones"),
            T("auto_luck_gravestone", "Auto Try Luck Gravestone"), T("auto_pray_gravestone", "Auto Pray Gravestone"),
            T("auto_dough_king_fully", "Auto Dough King Fully"), T("auto_phoenix_dungeon", "Auto Unlock Phoenix Dungeon")
        }},
        { title = "Buso/Aura Colours", items = { T("tp_barista", "Auto Teleport Barista Cousin"), B("buy_buso_recipes", "Buy Buso Haki Recipes"), T("auto_buy_haki_recipes", "Auto Buy Haki Recipes") }},
        { title = "Haki Quests", items = { T("auto_obs_v2", "Auto Observation V2"), T("auto_rainbow_colors", "Auto Rainbow Colors") }},
        { title = "Skull Guitar and Misc", items = { T("auto_skull_guitar", "Auto Skull Guitar"), T("auto_mat_skull_guitar", "Auto Farm Material Skull Guitar"), B("talk_with_stone", "Talk With Stone") }},
        { title = "Tushita + Yama", items = { T("auto_tushita", "Auto Tushita Sword"), T("auto_yama", "Auto Yama Sword") }},
        { title = "Cursed Dual Katana", items = { T("auto_cdk_fully", "Auto CDK Fully"), T("auto_bigmom", "Auto Bigmom"), T("auto_canvendish", "Auto Canvendish Sword"), T("auto_twin_hooks", "Auto Twin Hooks"), T("auto_serpent_bow", "Auto Serpent Bow"), T("auto_lei_accessory", "Auto Lei Accessory") }}
    }},
    { id = "combat_settings", name = "Combat Settings", sec = {
        { title = "Weapon & Position", items = { T("spin_position", "Auto Turn on Spin Position", "Quay tròn quanh quái") }},
        { title = "Global Skill Spam", items = {
            D("skill_weapon", "Choose Skill Weapon", {"Melee","Sword","Blox Fruit","Gun"}),
            D("choose_skills", "Choose Skills", {"Z, X, C","Z, X, C, V","All Skills (Z, X, C, V, F)"}),
            S("skill_delay", "Skill Delay (ms)", 10, 1000, 10), S("hold_z", "Hold Skill Z (ms)", 0, 1000, 10),
            S("hold_x", "Hold Skill X (ms)", 0, 1000, 10), S("hold_c", "Hold Skill C (ms)", 0, 1000, 10),
            S("hold_v", "Hold Skill V (ms)", 0, 1000, 10), S("hold_f", "Hold Skill F (ms)", 0, 1000, 10)
        }},
        { title = "Attack", items = { T("fast_attack", "Fast Attack", "Đánh Nhanh"), T("fast_attack_players", "Fast Attack Players"), T("double_m1_fruits", "Double Attack With M1 Fruits"), T("auto_shoot_gun", "Auto Shoot Gun (Risk)") }},
        { title = "Bring Mobs", items = { D("bring_mob_max", "Bring Mob Max", {"3","6","8","10"}), D("bring_mob_mode", "Bring Mob Mode", {"250","350","400","500"}), T("bring_mobs", "Bring Mobs", "Gom quái") }},
        { title = "Auto Abilities", items = { T("auto_buso", "Auto Turn on Buso"), T("auto_ken", "Auto Turn on Ken"), T("auto_race_v3", "Auto Turn on Race V3"), T("auto_race_v4", "Auto Turn on Race V4") }}
    }},
    { id = "stack_farming", name = "Stack Farming", sec = {
        { title = "Quest Farming", items = { T("auto_dressrosa", "Auto Travel Dressrosa"), T("auto_zou", "Auto Zou Quest") }},
        { title = "Multi Farm", items = { T("auto_elite_quest", "Auto Elite Quest"), T("auto_dough_king", "Auto Dough King"), T("auto_darkbeard", "Auto Darkbeard"), T("auto_farm_rip_indra", "Auto Farm Rip_indra"), T("auto_shark_anchor", "Auto Craft Item Shark Anchor"), T("auto_factory_raid", "Auto Factory Raid") }}
    }},
    { id = "pvp", name = "PVP", sec = {{ title = "Combat / Aimbot", items = {
        D("choose_pvp_player", "Choose Players", {"None"}), B("refresh_players", "Refresh Players"),
        T("tp_choose_player", "Teleport to choose players"), T("spectate_player", "Spectate Choose Players"),
        D("aim_mode", "Aim Mode", {"In Circle","Nearest","Selected Player"}), S("aim_radius", "Bán kính vòng aim PvP (px)", 50, 400, 10),
        T("aimbot_skills", "Aimbot Skills"), T("change_speed", "Change Speed"), S("pvp_speed", "Speed", 16, 350, 5),
        T("change_jump", "Change Jump Power"), S("jump_power", "Jump Power", 50, 300, 10), T("walk_on_water", "Walk On Water")
    }}}},
    { id = "fishing", name = "Fishing/Slap Fish", sec = {
        { title = "Câu Cá/Fishing Không hoạt ảnh", items = { D("fishing_rod", "Chọn Cần Câu", {"Fishing Rod","Golden Rod","Shark Rod"}), D("fishing_bait", "Chọn Mồi Câu", {"Basic Bait","Rare Bait","Mythical Bait"}), T("fishing_z_skill", "Auto Z Skill"), T("auto_fishing_quest", "Auto Fishing Quest"), T("auto_sell_fish", "Auto Sell Fish"), T("auto_tween_vortex", "Auto Tween To Event Fishing Spot"), T("auto_fishing", "Tự Động Câu Cá") }},
        { title = "Vả Cá/Slap Fish Event", items = { T("tp_sharkman_master", "Auto Teleport to Sharkman Master"), T("auto_slap_fish", "Auto Slap Fish") }}
    }},
    { id = "esp", name = "Esp", sec = {{ title = "ESP/Định Vị", items = {
        T("esp_berries", "Esp Berries"), T("esp_players", "Esp Players"), T("esp_chests", "Esp Chests"),
        T("esp_fruits", "Esp Fruits"), T("esp_islands", "Esp Island Location"), T("esp_aura_dealers", "Esp Aura Colour Dealers"),
        T("esp_gears", "Esp Gears"), T("esp_sea_event", "Esp SeaEvent Island"), T("esp_adv_dealer", "Esp Advanced Fruits Dealer")
    }}}},
    { id = "fruits_raid", name = "Fruits / Raid", sec = {
        { title = "Stock Fruits", items = { B("open_fruit_shop", "Open Fruit Shop"), B("random_fruits", "Random Fruits"), T("auto_buy_random_fruit", "Auto Buy Random Fruits"), T("store_fruits", "Store Fruits"), T("auto_tween_fruits", "Auto Tween Fruits") }},
        { title = "Raiding", items = { D("select_chip", "Select Chip", {"Flame","Ice","Quake","Light","Dark","Spider","Rumble","Magma","Buddha","Dough","Phoenix"}), T("auto_chip_fruit", "Auto Select Dungeon Chip From Using Fruits"), B("buy_chip_beli", "Buy Dungeon Chips [Beli]"), T("auto_buy_chip_fruit", "Auto Buy Dungeon Chips [Devil Fruit]"), T("pick_slot_raid", "Account Pick Slot Raid"), T("auto_multi_raid", "Auto Multi Raid"), T("auto_start_raid", "Auto Start Raid And Raid Full"), T("auto_awakening", "Auto Awakening") }},
        { title = "Dungeon Map", items = { B("tp_dungeons", "Teleport To Dungeons"), D("dungeon_difficulty", "Select Dungeon Difficulty", {"Normal","Hard","Nightmare"}), S("min_player_dungeon", "Min Player Start Dungeon", 1, 6, 1), T("acc_start_dungeon", "Account Start Dungeon"), T("auto_join_dungeon", "Auto Join Dungeon"), D("select_card_dungeon", "Chọn thẻ", {"Auto Best","Damage +","Cooldown -","Health +"}), T("auto_pick_card", "Tự động nhặt thẻ"), T("auto_raid_dungeon", "Auto Raid Dungeon") }}
    }},
    { id = "teleport_island", name = "Teleport Island", sec = {
        { title = "Travel - Worlds", items = { B("tp_sea1","Teleport to Sea 1"), B("tp_sea2","Teleport to Sea 2"), B("tp_sea3","Teleport to Sea 3") }},
        { title = "Travel - Island", items = { D("select_island", "Select Travelling", {"Port Town","Hydra Island","Great Tree","Floating Turtle","Castle on the Sea","Haunted Castle","Sea of Treats","Tiki Outpost"}), T("auto_travel", "Auto Travel", "Tự động bay đến đảo đã chọn") }}
    }},
    { id = "stats", name = "Stats", sec = {{ title = "Stats Configuration", items = { S("stats_value", "Stats Value", 1, 100, 1), T("auto_melee", "Auto Melee"), T("auto_swords", "Auto Swords"), T("auto_gun", "Auto Gun"), T("auto_blox_fruit", "Auto Blox Fruit"), T("auto_defense", "Auto Defense") }}}},
    { id = "upgrade_race", name = "Upgrade Race", sec = {
        { title = "Mirage Island Features", items = { T("auto_find_mirage", "Auto Find Mirage Island"), T("tp_highest_point", "Auto Tween To Highest Point"), T("auto_collect_gear", "Auto Collect Gear"), T("change_transparency", "Change Transparency Can See"), T("tp_adv_fruit_dealer", "Auto Tween Advanced Fruit Dealer") }},
        { title = "Mirage Island Chests", items = { T("auto_mirage_chest", "Auto Collect Mirage Chest"), T("auto_look_moon", "Auto Look At Moon") }},
        { title = "Trials Quests / Misc V4", items = { T("auto_pull_lever", "Auto Pull Lever (Fully)"), T("auto_train_v4", "Auto Train V4"), D("v4_gear", "Choose V4 Gear", {"Alpha","Beta","Domain"}), D("v4_gear_slot", "Choose V4 Gear Slot", {"Auto","Slot 1","Slot 2"}), T("auto_choose_v4_gears", "Auto Choose V4 Gears"), T("auto_buy_gear", "Auto Buy Gear"), T("tp_ancient_one", "Teleport to Ancient One"), T("tp_ancient_clock", "Teleport to Ancient Clock"), T("enable_auto_v3", "Enable Auto V3"), T("auto_complete_trial", "Auto Complete Trial Race"), T("reset_after_trial", "Reset After Trial"), T("auto_kill_after_trial", "Auto Kill Player After Trial"), T("auto_dodge_skill", "Auto Dodge Skill"), T("use_skill_kill_player", "Use Skill When Kill Player") }}
    }},
    { id = "sea_event", name = "Sea Event", sec = {
        { title = "Sea Event / Setting Sail", items = { B("remove_sky_fog", "Remove Sky Fog"), D("choose_boats", "Choose Boats", {"MarineGrandBrigade","BeastHunter","Miracle","Guardian"}), D("target_boat_owner", "Target Boat Owner", {"My Boat","Friend Boat"}), D("choose_sea_level", "Choose Sea Level", {"Lv 1","Lv 2","Lv 3","Lv 4","Lv 5","Lv 6"}), D("boat_speed", "Boat Speed", {"180","220","280","350"}), T("auto_sail_boat", "Auto Sail Boat"), T("auto_reset_boat_lost", "Auto Reset When Boat Is Lost"), D("choose_sea_event", "Choose Sea Event", {"All","Sea Beast","Terror Shark","Piranha","Shark","Fish Boat"}), T("auto_escape_rough_sea", "Auto Escape Rough Sea"), T("farm_m1_fruit_only", "Farm M1 Fruit Only"), T("farm_use_gun_only", "Farm Use Gun Only"), T("auto_farm_sea_event", "Auto Farm Sea Event") }},
        { title = "Leviathan Event", items = { D("enchant_scroll", "Select Enchant Scroll", {"CommonScroll","RareScroll","LegendaryScroll","MythicalScroll"}), T("auto_craft_scroll", "Auto Craft Enchant Scroll"), B("buy_frag_spy", "Buy Fragments with Spy"), T("auto_find_leviathan", "Auto Find Leviathan"), T("auto_destroy_idk", "Auto Destroy IDK"), T("auto_join_cannon", "Auto Join Cannon Leviathan"), T("auto_tp_frozen", "Auto Teleport Frozen Dimension"), T("auto_farm_leviathan", "Auto Farm Leviathan"), S("dmg_switch_segment", "Damage Before Switch Segment", 10000, 100000, 5000), T("rotate_levi_segments", "Rotate Leviathan Segments"), T("auto_shoot_heart", "Auto Shoot Leviathan Heart"), T("wait_ice_shoot_heart", "Wait for Ice Before Shooting Heart"), T("drive_hydra", "Auto Drive To Hydra Island"), T("drive_tiki", "Auto Drive To Tiki Outport"), T("ignite_hydra_lanterns", "Auto Ignite Hydra Lanterns (Draco V4)") }},
        { title = "Kitsune Island / Event", items = { T("auto_find_kitsune", "Auto Find Kitsune Island"), T("tp_shrine_actived", "Auto Teleport to Shrine Actived"), T("auto_collect_azure", "Auto Collect Azure Ember"), S("azure_ember_trade", "Azure Ember To Trade", 1, 25, 1), T("auto_trade_azure", "Auto Trade Azure Ember"), B("trade_items_azure", "Trade Items Azure"), B("talk_kitsune_statue", "Talk with kitsune statue") }}
    }},
    { id = "draco_prehistoric", name = "Draco/Prehistoric", sec = {
        { title = "Dojo Trainer", items = { T("auto_dojo_trainer", "Auto Dojo Trainer"), T("auto_dragon_hunter", "Auto Dragon Hunter") }},
        { title = "Drago Trial", items = { T("auto_drago_v1", "Auto Drago (V1)"), T("auto_drago_v2", "Auto Drago (V2)"), T("auto_drago_v3", "Auto Drago (V3)"), T("auto_draco_v4_fully", "Auto Draco V4 Fully"), T("auto_trial_draco_v4", "Auto Complete Trial Draco V4"), T("auto_train_draco_v4", "Auto Train Draco v4"), T("tween_draco_trials", "Tween to Drago Trials"), T("swap_drago_race", "Swap Drago Race"), T("upgrade_dragon_talon", "Upgrade Dragon Talon With Uzoth") }},
        { title = "Prehistoric Island", items = { B("craft_dragonheart", "Craft Dragonheart"), B("craft_dragonstorm", "Craft Dragonstorm"), B("craft_volcanic_magnet", "Craft Volcanic Magnet"), T("auto_craft_magnet", "Auto Craft Volcanic Magnet"), T("auto_prehistoric_fully", "Auto Prehistoric Fully"), T("auto_find_prehistoric", "Auto Find Prehistoric Island"), T("auto_spawn_prehistoric", "Auto Spawn Prehistoric Island"), D("prehistoric_attack_method", "Choose Attack Method", {"Kill Aura","Normal Attack"}), D("patching_mode", "Patching Mode", {"Safe","Fast"}), T("auto_patch_prehistoric", "Auto Patch Prehistoric Event"), T("use_skull_guitar_patch", "Use Skull Guitar for Patching"), T("auto_collect_dino_bones", "Auto Collect Dino Bones"), T("auto_collect_dragon_eggs", "Auto Collect Dragon Eggs"), T("reset_volcano_after_loot", "Reset Volcano After Collecting Loot"), T("auto_reset_volcano", "Auto Reset When Complete Volcano") }}
    }},
    { id = "settings", name = "Settings", sec = {
        { title = "Config", items = { D("language", "Language", {"Tiếng Việt","English"}), B("copy_config", "Copy Config"), B("reset_config", "Reset Config") }},
        { title = "Teleports & Misc", items = {
            T("instant_tp", "Instant TP"), S("tween_speed", "Tween Speed", 100, 500, 10),
            T("auto_destroy_lava", "Auto Destroy Lava"), T("auto_load_script", "Auto Load Script"),
            B("redeem_all_codes", "Redeem All Codes"), T("auto_redeem_codes", "Auto Redeem All Codes"),
            D("choose_team", "Choose Team", {"Marines","Pirates"}), B("join_team", "Join Selected Team"),
            B("low_cpu", "Turn on Low CPU"), T("noclip", "Character Noclip"), T("auto_low_cpu", "Auto Turn on Low CPU"),
            T("stop_chalice_fist", "Stop when got God's Chalice/Fist of Darkness"), T("panic_mode", "Panic Mode"),
            T("anti_afk", "Anti AFK"), T("remove_hit_vfx", "Remove Hit VFX"), T("remove_death_vfx", "Remove Death & Respawn VFX"),
            T("disable_notify", "Disable Notify")
        }}
    }},
    { id = "discord_webhook", name = "Discord Webhook", sec = {
        { title = "Webhook settings", items = { X("webhook_url", "Webhook URL", "https://discord.com/api/webhooks/..."), D("ping_mode", "Chế độ ping Discord", {"Không ping","Ping User ID","Ping @everyone"}), X("discord_user_id", "Discord User ID", "ID người nhận") }},
        { title = "Account reports", items = { T("account_profile_alert", "Account Profile Alert"), B("send_report_now", "Gửi báo cáo tài khoản ngay"), T("stored_fruit_alert", "Stored Fruit Alert"), D("fruit_rarity_alert", "Rarity trái cần thông báo", {"All","Legendary+","Mythical Only"}) }},
        { title = "Event alerts", items = { T("prehistoric_alert", "Prehistoric Island Alert"), T("frozen_alert", "Frozen Dimension Alert"), T("mirage_alert", "Mirage Island Alert"), T("spy_ready_alert", "Spy Ready Alert") }}
    }}
}

--// GUI: Outer Transparent Glass Frame + Top-Left Orca Logo + Separated Panels
local GuiParent = (gethui and gethui()) or game:GetService("CoreGui")
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PhantomHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() ScreenGui.Parent = GuiParent end)
if not ScreenGui.Parent then ScreenGui.Parent = LP:WaitForChild("PlayerGui") end

local function mk(cls, props, parent)
    local o = Instance.new(cls)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end
local function corner(p, r) mk("UICorner", { CornerRadius = UDim.new(0, r or 8) }, p) end
local function stroke(p, c, t, tr) mk("UIStroke", { Color = c, Thickness = t or 1, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p) end

local ORCA_B64 = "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"
local function b64dec(data)
    if crypt and crypt.base64decode then return crypt.base64decode(data) end
    if syn and syn.crypt and syn.crypt.base64 and syn.crypt.base64.decode then return syn.crypt.base64.decode(data) end
    if base64_decode then return base64_decode(data) end
    local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    data = data:gsub("[^"..b.."=]", "")
    return (data:gsub(".", function(x)
        if x == "=" then return "" end
        local r, f = "", (b:find(x) - 1)
        for i = 6, 1, -1 do r = r .. (f % 2^i - f % 2^(i-1) > 0 and "1" or "0") end
        return r
    end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
        if #x ~= 8 then return "" end
        local c = 0
        for i = 1, 8 do c = c + (x:sub(i,i) == "1" and 2^(8-i) or 0) end
        return string.char(c)
    end))
end
local LogoAssetId = ""
if getcustomasset and writefile then
    pcall(function()
        if not (isfile and isfile("PhantomHub_Orca.png")) then writefile("PhantomHub_Orca.png", b64dec(ORCA_B64)) end
        LogoAssetId = getcustomasset("PhantomHub_Orca.png")
    end)
end

local function buildOrcaBadge(parent, sizePx)
    local badge = mk("Frame", { Size = UDim2.fromOffset(sizePx, sizePx), BackgroundColor3 = Color3.fromRGB(14, 10, 13), BorderSizePixel = 0 }, parent)
    corner(badge, sizePx)
    stroke(badge, Color3.fromRGB(239, 68, 68), 2, 0.05)
    mk("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 12, 18)), ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 8, 10)) }), Rotation = 135 }, badge)
    if LogoAssetId ~= "" then
        local img = mk("ImageLabel", { Size = UDim2.fromScale(0.92, 0.92), Position = UDim2.fromScale(0.04, 0.04), BackgroundTransparency = 1, Image = LogoAssetId, ScaleType = Enum.ScaleType.Fit }, badge)
        corner(img, sizePx)
    else
        local ring = mk("Frame", { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12), BackgroundTransparency = 1 }, badge)
        corner(ring, sizePx); stroke(ring, Color3.fromRGB(248, 113, 113), 1.4, 0.35)
        mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = math.floor(sizePx * 0.42), TextColor3 = Color3.fromRGB(248, 113, 113), Text = "PH" }, badge)
    end
    return badge
end

local Win = mk("Frame", {
    Name = "HubWindow", Size = UDim2.fromOffset(740, 470), Position = UDim2.new(0.5, -370, 0.5, -235),
    BackgroundColor3 = Color3.fromRGB(16, 14, 17), BackgroundTransparency = 0.62, Active = true, Draggable = true
}, ScreenGui)
corner(Win, 14); stroke(Win, Color3.fromRGB(220, 38, 38), 1.4, 0.25)

local Header = mk("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1 }, Win)
local HLogo = buildOrcaBadge(Header, 30); HLogo.Position = UDim2.fromOffset(10, 6)
mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, RichText = true, Font = Enum.Font.GothamBold, TextSize = 15, Text = '<font color="#ef4444">Phantom Hub</font> <font color="#f4f4f5">: Blox Fruits</font>' }, Header)

local Body = mk("Frame", { Size = UDim2.new(1, -16, 1, -50), Position = UDim2.fromOffset(8, 42), BackgroundTransparency = 1 }, Win)
local Sidebar = mk("Frame", { Size = UDim2.new(0, 184, 1, 0), BackgroundColor3 = Color3.fromRGB(12, 11, 13), BackgroundTransparency = 0.08 }, Body)
corner(Sidebar, 10); stroke(Sidebar, Color3.fromRGB(64, 64, 74), 1, 0.25)

local SearchBox = mk("TextBox", {
    Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Color3.fromRGB(30, 27, 33), TextColor3 = Color3.fromRGB(244, 244, 245),
    PlaceholderText = "Search section or Func", PlaceholderColor3 = Color3.fromRGB(161, 161, 170),
    Font = Enum.Font.Gotham, TextSize = 12, Text = "", ClearTextOnFocus = false
}, Sidebar)
corner(SearchBox, 8); stroke(SearchBox, Color3.fromRGB(64, 64, 74), 1, 0.2)

local TabList = mk("ScrollingFrame", { Size = UDim2.new(1, -8, 1, -46), Position = UDim2.fromOffset(4, 42), BackgroundTransparency = 1, ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, Sidebar)
mk("UIListLayout", { Padding = UDim.new(0, 2) }, TabList)

local ContentWrap = mk("Frame", { Size = UDim2.new(1, -192, 1, 0), Position = UDim2.fromOffset(192, 0), BackgroundColor3 = Color3.fromRGB(14, 12, 15), BackgroundTransparency = 0.1 }, Body)
corner(ContentWrap, 10); stroke(ContentWrap, Color3.fromRGB(64, 64, 74), 1, 0.25)

local TabTitleLbl = mk("TextLabel", { Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 6), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = "Discord" }, ContentWrap)
local ContentScroll = mk("ScrollingFrame", { Size = UDim2.new(1, -14, 1, -40), Position = UDim2.fromOffset(7, 36), BackgroundTransparency = 1, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, ContentWrap)
mk("UIListLayout", { Padding = UDim.new(0, 10) }, ContentScroll)

--// Hop Server Floating Menu Popup
local HopWin = mk("Frame", {
    Name = "HopServerMenu", Size = UDim2.fromOffset(360, 340), Position = UDim2.new(0.5, -180, 0.5, -170),
    BackgroundColor3 = Color3.fromRGB(16, 14, 17), BackgroundTransparency = 0.08, Visible = false, Active = true, Draggable = true, ZIndex = 40
}, ScreenGui)
corner(HopWin, 12); stroke(HopWin, Color3.fromRGB(220, 38, 38), 1.4, 0.15)
mk("TextLabel", { Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(12, 4), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.fromRGB(248, 113, 113), TextXAlignment = Enum.TextXAlignment.Left, Text = "Phantom Hub : Hop Server", ZIndex = 41 }, HopWin)
local HopClose = mk("TextButton", { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -32, 0, 6), BackgroundColor3 = Color3.fromRGB(220, 38, 38), Text = "X", TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 42 }, HopWin)
corner(HopClose, 6)
HopClose.MouseButton1Click:Connect(function() HopWin.Visible = false end)

local HopQuick = mk("Frame", { Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 38), BackgroundTransparency = 1, ZIndex = 41 }, HopWin)
mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, HopQuick)
local HopList = mk("ScrollingFrame", { Size = UDim2.new(1, -16, 1, -78), Position = UDim2.fromOffset(8, 74), BackgroundColor3 = Color3.fromRGB(22, 19, 25), ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 41 }, HopWin)
corner(HopList, 8); mk("UIListLayout", { Padding = UDim.new(0, 4) }, HopList)

local function refreshHopMenu()
    for _, c in ipairs(HopList:GetChildren()) do if not c:IsA("UIListLayout") then c:Destroy() end end
    local servers = getServerCandidates()
    table.sort(servers, function(a, b) return (a.playing or 99) < (b.playing or 99) end)
    for i = 1, math.min(#servers, 20) do
        local s = servers[i]
        local row = mk("TextButton", {
            Size = UDim2.new(1, -6, 0, 30), BackgroundColor3 = Color3.fromRGB(30, 27, 34),
            TextColor3 = Color3.fromRGB(244, 244, 245), Font = Enum.Font.Gotham, TextSize = 11.5,
            Text = ("  #%d  |  %d/%d Players  |  %dms"):format(i, s.playing or 0, s.maxPlayers or 12, s.ping or 0),
            TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 42
        }, HopList)
        corner(row, 6)
        row.MouseButton1Click:Connect(function()
            visitedServers[s.id] = true
            if Cfg.auto_load_script and queue_on_teleport and _G.PhantomSource then pcall(queue_on_teleport, _G.PhantomSource) end
            TpS:TeleportToPlaceInstance(game.PlaceId, s.id, LP)
        end)
    end
end
for _, q in ipairs({ {"Random", function() hopServer("random") end}, {"Low Player", function() hopServer("lowest_player") end}, {"Low Ping", function() hopServer("lowest_ping") end}, {"Refresh", function() task.spawn(refreshHopMenu) end} }) do
    local b = mk("TextButton", { Size = UDim2.fromOffset(80, 28), BackgroundColor3 = Color3.fromRGB(220, 38, 38), TextColor3 = Color3.new(1,1,1), Font = Enum.Font.GothamBold, TextSize = 11.5, Text = q[1], ZIndex = 42 }, HopQuick)
    corner(b, 6); b.MouseButton1Click:Connect(q[2])
end
openHopMenu = function(force)
    HopWin.Visible = (force ~= nil) and force or (not HopWin.Visible)
    if HopWin.Visible then task.spawn(refreshHopMenu) end
end
if Cfg.auto_open_hop_menu then openHopMenu(true) end

-- Toast Notification
local ToastLbl = mk("TextLabel", { Size = UDim2.fromOffset(290, 34), Position = UDim2.new(1, -306, 1, -48), BackgroundColor3 = Color3.fromRGB(15, 23, 42), TextColor3 = Color3.fromRGB(244, 244, 245), Font = Enum.Font.GothamMedium, TextSize = 12, Visible = false, TextWrapped = true }, ScreenGui)
corner(ToastLbl, 8); stroke(ToastLbl, Color3.fromRGB(220, 38, 38), 1.5)
_G.PhantomNotify = function(msg) ToastLbl.Text = "  " .. tostring(msg); ToastLbl.Visible = true; task.delay(2.5, function() ToastLbl.Visible = false end) end

-- Dynamic Render
local InfoRefs, TabButtons, ActiveTabId = {}, {}, "discord"
local function renderContent()
    for _, c in ipairs(ContentScroll:GetChildren()) do if not c:IsA("UIListLayout") then c:Destroy() end end
    InfoRefs = {}
    local q = SearchBox.Text:lower()
    local curTab = TABS[1]
    for _, t in ipairs(TABS) do if t.id == ActiveTabId then curTab = t break end end
    TabTitleLbl.Text = curTab.name

    for _, sec in ipairs(curTab.sec) do
        local matched = {}
        for _, it in ipairs(sec.items) do
            local hay = ((it.label or "") .. " " .. (it.sub or "") .. " " .. (it.text or "") .. " " .. sec.title):lower()
            if q == "" or hay:find(q, 1, true) then table.insert(matched, it) end
        end
        if #matched > 0 then
            local card = mk("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(20, 18, 22), BackgroundTransparency = 0.08 }, ContentScroll)
            corner(card, 10); stroke(card, Color3.fromRGB(52, 52, 60), 1, 0.2)
            mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, card)
            mk("UIListLayout", { Padding = UDim.new(0, 6) }, card)
            mk("TextLabel", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromRGB(244, 244, 245), Text = sec.title }, card)
            local div = mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(239, 68, 68), BorderSizePixel = 0 }, card)
            mk("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.9) }) }, div)

            for _, it in ipairs(matched) do
                if it.t == "info" or it.t == "chk" then
                    local lbl = mk("TextLabel", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(25, 23, 28), TextColor3 = Color3.fromRGB(226, 232, 240), Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Text = it.t == "chk" and "Checking Farm..." or it.text }, card)
                    corner(lbl, 8); mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, lbl)
                    if it.id then InfoRefs[it.id] = lbl end
                elseif it.t == "btn" or it.t == "tgl" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, it.sub and 48 or 36), BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8)
                    mk("TextLabel", { Size = UDim2.new(1, -90, 0, 18), Position = UDim2.fromOffset(10, it.sub and 6 or 9), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12.5, TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = it.label }, row)
                    if it.sub then mk("TextLabel", { Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(10, 24), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Color3.fromRGB(161, 161, 170), TextXAlignment = Enum.TextXAlignment.Left, Text = it.sub, TextTruncate = Enum.TextTruncate.AtEnd }, row) end
                    if it.t == "btn" then
                        local btn = mk("TextButton", { Size = UDim2.fromOffset(72, 26), Position = UDim2.new(1, -82, 0.5, -13), BackgroundColor3 = Color3.fromRGB(220, 38, 38), TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 12, Text = "Click" }, row)
                        corner(btn, 7)
                        btn.MouseButton1Click:Connect(function() if Actions[it.id] then task.spawn(Actions[it.id]) else notify("Thực thi: " .. it.label) end end)
                    else
                        local box = mk("TextButton", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -34, 0.5, -11), BackgroundColor3 = Cfg[it.id] and Color3.fromRGB(220, 38, 38) or Color3.fromRGB(15, 23, 42), Text = Cfg[it.id] and "✓" or "", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 14 }, row)
                        corner(box, 5); stroke(box, Color3.fromRGB(220, 38, 38), 1.5)
                        box.MouseButton1Click:Connect(function()
                            Cfg[it.id] = not Cfg[it.id]
                            box.BackgroundColor3 = Cfg[it.id] and Color3.fromRGB(220, 38, 38) or Color3.fromRGB(15, 23, 42)
                            box.Text = Cfg[it.id] and "✓" or ""
                            saveCfg()
                            if not isFarmingActive() then stopTween() end
                            if it.id == "low_cpu" and Cfg[it.id] then Actions.low_cpu() end
                            if it.id == "auto_open_hop_menu" then openHopMenu(Cfg[it.id]) end
                        end)
                    end
                elseif it.t == "drp" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8); mk("UIListLayout", {}, row)
                    local head = mk("TextButton", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12.5, TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = "  " .. it.label .. ": " .. tostring(Cfg[it.id] or it.opts[1]) }, row)
                    local menu = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, row)
                    mk("UIListLayout", { Padding = UDim.new(0, 2) }, menu)
                    for _, opt in ipairs(it.opts) do
                        local ob = mk("TextButton", { Size = UDim2.new(1, -12, 0, 24), BackgroundColor3 = Color3.fromRGB(34, 30, 36), TextColor3 = Color3.fromRGB(226, 232, 240), Font = Enum.Font.Gotham, TextSize = 12, Text = "  " .. opt, TextXAlignment = Enum.TextXAlignment.Left }, menu)
                        corner(ob, 5)
                        ob.MouseButton1Click:Connect(function() Cfg[it.id] = opt; head.Text = "  " .. it.label .. ": " .. opt; menu.Visible = false; saveCfg() end)
                    end
                    head.MouseButton1Click:Connect(function() menu.Visible = not menu.Visible end)
                elseif it.t == "sld" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8)
                    local val = tonumber(Cfg[it.id]) or it.min
                    mk("TextLabel", { Size = UDim2.new(1, -80, 0, 20), Position = UDim2.fromOffset(10, 5), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = it.label }, row)
                    local vLbl = mk("TextLabel", { Size = UDim2.fromOffset(60, 20), Position = UDim2.new(1, -68, 0, 5), BackgroundColor3 = Color3.fromRGB(15, 20, 28), Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(244, 244, 245), Text = tostring(val) }, row)
                    corner(vLbl, 5)
                    local bar = mk("TextButton", { Size = UDim2.new(1, -20, 0, 8), Position = UDim2.fromOffset(10, 32), BackgroundColor3 = Color3.fromRGB(39, 34, 40), Text = "", AutoButtonColor = false }, row)
                    corner(bar, 4)
                    local fill = mk("Frame", { Size = UDim2.new((val - it.min) / (it.max - it.min), 0, 1, 0), BackgroundColor3 = Color3.fromRGB(220, 38, 38) }, bar)
                    corner(fill, 4)
                    local drag = false
                    local function upd(x)
                        local pct = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
                        local v = math.floor((it.min + pct * (it.max - it.min)) / it.step + 0.5) * it.step
                        Cfg[it.id] = v; vLbl.Text = tostring(v); fill.Size = UDim2.new((v - it.min) / (it.max - it.min), 0, 1, 0)
                    end
                    bar.InputBegan:Connect(function(inp) if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then drag = true; upd(inp.Position.X) end end)
                    UIS.InputChanged:Connect(function(inp) if drag and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then upd(inp.Position.X) end end)
                    UIS.InputEnded:Connect(function(inp) if drag and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then drag = false; saveCfg() end end)
                elseif it.t == "inp" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8)
                    mk("TextLabel", { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 4), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = it.label }, row)
                    local tb = mk("TextBox", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 24), BackgroundColor3 = Color3.fromRGB(15, 20, 28), TextColor3 = Color3.fromRGB(244, 244, 245), PlaceholderText = it.ph or "", Font = Enum.Font.Gotham, TextSize = 12, Text = tostring(Cfg[it.id] or ""), ClearTextOnFocus = false }, row)
                    corner(tb, 5)
                    tb.FocusLost:Connect(function() Cfg[it.id] = tb.Text; saveCfg() end)
                end
            end
        end
    end
end

for _, tab in ipairs(TABS) do
    local row = mk("Frame", { Size = UDim2.new(1, -6, 0, 28), BackgroundColor3 = Color3.fromRGB(220, 38, 38), BackgroundTransparency = tab.id == ActiveTabId and 0.85 or 1 }, TabList)
    corner(row, 7)
    local bar = mk("Frame", { Size = UDim2.new(0, 3, 0.65, 0), Position = UDim2.new(0, 3, 0.175, 0), BackgroundColor3 = Color3.fromRGB(220, 38, 38), Visible = tab.id == ActiveTabId }, row)
    corner(bar, 3)
    local tb = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = tab.id == ActiveTabId and Color3.new(1, 1, 1) or Color3.fromRGB(203, 213, 225), Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Text = "   " .. tab.name }, row)
    TabButtons[tab.id] = { row = row, bar = bar, tb = tb }
    tb.MouseButton1Click:Connect(function()
        ActiveTabId = tab.id
        for id, o in pairs(TabButtons) do
            local act = id == ActiveTabId
            o.row.BackgroundTransparency = act and 0.85 or 1; o.bar.Visible = act
            o.tb.TextColor3 = act and Color3.new(1, 1, 1) or Color3.fromRGB(203, 213, 225)
        end
        renderContent()
    end)
end
SearchBox:GetPropertyChangedSignal("Text"):Connect(renderContent)
renderContent()

--// Circular Orca Toggle Button + Ctrl Keybind
local function toggleHub(force) Win.Visible = (force ~= nil) and force or (not Win.Visible) end
_G.PhantomHubToggle = toggleHub

local ToggleWrap = mk("Frame", { Name = "PhantomOrcaToggle", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 14, 0.5, -22), BackgroundTransparency = 1, Active = true, Draggable = true, ZIndex = 60 }, ScreenGui)
buildOrcaBadge(ToggleWrap, 44)
local ToggleHit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 65 }, ToggleWrap)
ToggleHit.MouseButton1Click:Connect(function() toggleHub() end)

UIS.InputBegan:Connect(function(inp, gp)
    if not gp and (inp.KeyCode == Enum.KeyCode.LeftControl or inp.KeyCode == Enum.KeyCode.RightControl) then toggleHub() end
end)

--// Runtime Loops (Physics Restore, PVP Walk/Jump, Anti-AFK, Farm, Stats/Fruits, ESP)
LP.Idled:Connect(function()
    if Cfg.anti_afk then pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new()) end) end
end)

RunS.Stepped:Connect(function()
    local c, r, h = char(), hrp(), hum()
    if not c or not r or not h then return end
    local active = isFarmingActive() and not hasRareDrop()

    if active then
        wasFarming = true
        for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
        lockHover(r, h)
        if r.Position.Y < 4 and not Cfg.auto_farm_sea_event then
            r.CFrame = CFrame.new(r.Position.X, 18, r.Position.Z)
        end
    else
        if wasFarming then
            wasFarming = false
            stopTween()
        elseif Cfg.noclip then
            for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
        end
        if Cfg.change_speed then h.WalkSpeed = tonumber(Cfg.pvp_speed) or 100 end
        if Cfg.change_jump then h.JumpPower = tonumber(Cfg.jump_power) or 50 end
    end

    if Cfg.walk_on_water and not active then
        local water = workspace:FindFirstChild("WaterBasePlane", true)
        if water and r.Position.Y < 15 then
            water.Size = Vector3.new(1000, 112, 1000)
            water.Position = Vector3.new(r.Position.X, water.Position.Y, r.Position.Z)
        end
    end
end)

-- Live Status & Anti-Ban Hop Timer
task.spawn(function()
    local lastHop, lastReport = tick(), tick()
    while task.wait(1) do
        local function fmt(s) s = math.floor(s); return ("%02dh %02dm %02ds"):format(math.floor(s/3600), math.floor((s%3600)/60), s%60) end
        if InfoRefs.srv_uptime then InfoRefs.srv_uptime.Text = "Server Uptime\n" .. fmt(workspace.DistributedGameTime) end
        if InfoRefs.srv_session then InfoRefs.srv_session.Text = "Time in Server\n" .. fmt(tick() - startTick) end
        if InfoRefs.checking_farm_box then
            local on = {}
            for _, k in ipairs({"auto_farm","accept_quests","auto_farm_boss","auto_farm_nearest","fast_attack","bring_mobs","auto_collect_chest"}) do
                if Cfg[k] then table.insert(on, k) end
            end
            InfoRefs.checking_farm_box.Text = "Checking Farm\nĐang Bật: " .. (#on > 0 and table.concat(on, ", ") or "Không có")
        end
        if Cfg.anti_ban_hop and tick() - lastHop >= 1800 and not hasRareDrop() then lastHop = tick(); hopServer("random") end
        if Cfg.account_profile_alert and tick() - lastReport >= 300 and Cfg.webhook_url and #Cfg.webhook_url > 20 then lastReport = tick(); Actions.send_report_now() end
    end
end)

-- Main Farm Loop (Jitter-free hover + Quest + Island Fallback)
task.spawn(function()
    while task.wait(0.12) do
        if hasRareDrop() or not isFarmingActive() then
            if wasFarming then stopTween() end
        elseif Cfg.auto_travel then
            local cf = ISLANDS[Cfg.select_island or "Castle on the Sea"]
            if cf then tweenTo(cf) end
        elseif Cfg.tp_choose_player and Cfg.choose_pvp_player then
            local tp = P:FindFirstChild(Cfg.choose_pvp_player)
            if tp and tp.Character and tp.Character:FindFirstChild("HumanoidRootPart") then
                tweenTo(tp.Character.HumanoidRootPart.CFrame * CFrame.new(0, 6, 4))
            end
        elseif Cfg.auto_farm or Cfg.auto_farm_nearest or Cfg.auto_farm_boss then
            local r = hrp()
            local enemies = workspace:FindFirstChild("Enemies")
            if r and enemies then
                local qName, qLvl, qMob, qPos, mPos
                local questReady = true
                if Cfg.auto_farm then
                    local mode = Cfg.choose_farm_target or "Level"
                    if mode == "Bones" and Sea3 then
                        qName, qLvl, qMob, qPos, mPos = "HauntedQuest1", 1, "Reborn Skeleton", CFrame.new(-9479, 142, 5566), CFrame.new(-9506, 172, 6117)
                    elseif mode == "Cake Prince" and Sea3 then
                        qName, qLvl, qMob, qPos, mPos = "CakeQuest1", 1, "Cookie Crafter", CFrame.new(-2021, 38, -12028), CFrame.new(-2150, 70, -12100)
                    else
                        qName, qLvl, qMob, qPos, mPos = getLevelQuest()
                    end
                    questReady = ensureQuest(qName, qLvl, qPos, qMob)
                end

                if questReady then
                    local best, bestDist = nil, math.huge
                    local maxRange = Cfg.auto_farm_nearest and (tonumber(Cfg.farm_around_range) or 500) or 1e5
                    for _, m in ipairs(enemies:GetChildren()) do
                        local mh, mr = m:FindFirstChildOfClass("Humanoid"), m:FindFirstChild("HumanoidRootPart")
                        if mh and mr and mh.Health > 0 then
                            local okTarget = true
                            if Cfg.auto_farm_boss then okTarget = m.Name:find(Cfg.choose_boss or "", 1, true) ~= nil
                            elseif Cfg.auto_farm and Cfg.choose_farm_target == "Bones" then
                                okTarget = m.Name:find("Skeleton") or m.Name:find("Zombie") or m.Name:find("Demonic") or m.Name:find("Mummy")
                            elseif Cfg.auto_farm and qMob then
                                okTarget = m.Name:find(qMob, 1, true) ~= nil
                            end
                            local d = (mr.Position - r.Position).Magnitude
                            if okTarget and d < bestDist and d <= maxRange then best, bestDist = m, d end
                        end
                    end

                    if best and best:FindFirstChild("HumanoidRootPart") then
                        local hOffset = math.max(tonumber(Cfg.farm_height) or 30, 12)
                        tweenTo(best.HumanoidRootPart.CFrame * CFrame.new(0, hOffset, 0))
                        equipByType(Cfg.choose_weapon or "Sword")
                        if Cfg.bring_mobs and bestDist < 80 then
                            pcall(function() sethiddenproperty(LP, "SimulationRadius", math.huge) end)
                            local brought, lim, rad = 0, tonumber(Cfg.bring_mob_max) or 6, tonumber(Cfg.bring_mob_mode) or 400
                            for _, m in ipairs(enemies:GetChildren()) do
                                if brought >= lim then break end
                                local mr, mh = m:FindFirstChild("HumanoidRootPart"), m:FindFirstChildOfClass("Humanoid")
                                if m ~= best and mr and mh and mh.Health > 0 and m.Name == best.Name and (mr.Position - best.HumanoidRootPart.Position).Magnitude <= rad then
                                    mr.CFrame = best.HumanoidRootPart.CFrame; mr.CanCollide = false; brought = brought + 1
                                end
                            end
                        end
                        if Cfg.fast_attack and bestDist <= 70 then doFastAttack({ best }) end
                        if Cfg.auto_buso and char() and not char():FindFirstChild("HasBuso") then commF("Buso") end
                    elseif Cfg.auto_farm and (qMob or mPos) then
                        local spCF = (qMob and findEnemySpawnCF(qMob)) or mPos
                        if spCF then tweenTo(spCF * CFrame.new(0, 25, 0)) end
                    elseif Cfg.auto_farm_boss and Cfg.hop_after_boss then
                        hopServer("lowest_player")
                    end
                end
            end
        end
    end
end)

-- Auto Stats, Fruits, Bones, Chests, Codes
task.spawn(function()
    if Cfg.auto_low_cpu then Actions.low_cpu() end
    if Cfg.auto_redeem_codes then Actions.redeem_all_codes() end
    while task.wait(0.8) do
        local pts = tonumber(Cfg.stats_value) or 1
        if Cfg.auto_melee then commF("AddPoint", "Melee", pts) end
        if Cfg.auto_swords then commF("AddPoint", "Sword", pts) end
        if Cfg.auto_gun then commF("AddPoint", "Gun", pts) end
        if Cfg.auto_blox_fruit then commF("AddPoint", "Demon Fruit", pts) end
        if Cfg.auto_defense then commF("AddPoint", "Defense", pts) end
        if Cfg.auto_random_bones then commF("Bones", "Buy", 1, 1) end
        if Cfg.auto_buy_random_fruit then commF("Cousin", "Buy") end
        if Cfg.store_fruits then
            for _, t in ipairs(LP.Backpack:GetChildren()) do
                if t:IsA("Tool") and t.Name:find("Fruit") then commF("StoreFruit", t:GetAttribute("OriginalName") or t.Name, t) end
            end
        end
        if Cfg.auto_collect_chest and not hasRareDrop() then
            local count = 0
            for _, v in ipairs(workspace:GetDescendants()) do
                if not Cfg.auto_collect_chest then break end
                if v.Name:find("Chest") and v:IsA("BasePart") and v:FindFirstChild("TouchInterest") then
                    tweenTo(v.CFrame); count = count + 1; task.wait(0.35)
                    if Cfg.auto_hop_chest and count >= (tonumber(Cfg.chest_limit_hop) or 45) then hopServer("lowest_player"); break end
                end
            end
        end
    end
end)

-- Lightweight ESP Updater
task.spawn(function()
    local espFolder = mk("Folder", { Name = "PhantomESP" }, ScreenGui)
    while task.wait(1.5) do
        espFolder:ClearAllChildren()
        local r = hrp()
        if not r then continue end
        local function tag(part, txt, col)
            local bb = mk("BillboardGui", { Adornee = part, Size = UDim2.fromOffset(120, 28), AlwaysOnTop = true }, espFolder)
            mk("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = col, Font = Enum.Font.GothamBold, TextSize = 11, TextStrokeTransparency = 0.4, Text = ("%s [%.0fm]"):format(txt, (part.Position - r.Position).Magnitude) }, bb)
        end
        if Cfg.esp_fruits then for _, v in ipairs(workspace:GetChildren()) do if v.Name:find("Fruit") and v:FindFirstChild("Handle") then tag(v.Handle, v.Name, Color3.fromRGB(248, 113, 113)) end end end
        if Cfg.esp_players then for _, p in ipairs(P:GetPlayers()) do if p ~= LP and p.Character and p.Character:FindFirstChild("Head") then tag(p.Character.Head, p.Name, Color3.fromRGB(96, 165, 250)) end end end
        if Cfg.esp_chests then for _, v in ipairs(workspace:GetChildren()) do if v.Name:find("Chest") and v:IsA("BasePart") then tag(v, v.Name, Color3.fromRGB(250, 204, 21)) end end end
    end
end)

notify("Phantom Hub : Blox Fruits đã tải! (Ctrl hoặc nút Orca để bật/tắt)")
-- eof
