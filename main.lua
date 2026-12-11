-- Phantom Hub : Blox Fruits | RealKid/Banana-Grade Single-File Luau
-- UI: Outer transparent glass frame + top-left Orca logo + separated Sidebar/Content (matching preview & ref)
-- Toggle: Circular Orca button (PhantomHub_Logo.png / built-in crimson emblem) + LeftCtrl / RightCtrl
-- Access: Internal (PlayerGui/CoreGui + ReplicatedStorage.Remotes + HttpService | 0 __namecall hooks)
-- Grades: [A] Roblox API | [B] Blox Fruits PlaceId/Remote/Quest | [C] Unverified live build offsets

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
    select_island = "Castle on the Sea", logo_url = ""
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

--// Safe Helpers & Anti-Ban Guards
local req = (syn and syn.request) or http_request or request or (fluxus and fluxus.request)
local startTick = tick()
local lastRemote = 0
local visitedServers = { [game.JobId] = true }
local activeTween = nil

local function char() return LP.Character end
local function hrp() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c = char() return c and c:FindFirstChildOfClass("Humanoid") end

local function commF(...) -- [B] Rate-limited CommF_ wrapper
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
end

local function notify(msg)
    if Cfg.disable_notify then return end
    if _G.PhantomNotify then _G.PhantomNotify(msg) end
end

--// Anti-Sea-Dive & Safe Tween Engine (Fixes flying into the ocean / falling under map)
local function setBodyLock(on)
    local r, h = hrp(), hum()
    if not r or not h then return end
    if on then
        h.Sit = false
        h.PlatformStand = false
        local bv = r:FindFirstChild("PhantomBV") or Instance.new("BodyVelocity")
        bv.Name = "PhantomBV"
        bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
        bv.Velocity = Vector3.zero
        bv.Parent = r
    else
        if r:FindFirstChild("PhantomBV") then r.PhantomBV:Destroy() end
    end
end

local function stopTween()
    if activeTween then pcall(function() activeTween:Cancel() end) activeTween = nil end
    setBodyLock(false)
end

local function tweenTo(targetCF, allowLowY)
    local r = hrp()
    if not r or not targetCF then return end
    local pos = targetCF.Position
    if (not allowLowY) and pos.Y < 10 then
        targetCF = CFrame.new(pos.X, 18, pos.Z)
    end
    setBodyLock(true)
    local dist = (r.Position - targetCF.Position).Magnitude
    if dist < 6 then r.CFrame = targetCF; return end
    if Cfg.instant_tp and dist < 2500 then r.CFrame = targetCF; return end
    local spd = math.clamp(tonumber(Cfg.tween_speed) or 300, 100, 500)
    local dur = math.max(dist / spd, 0.05)
    if activeTween then pcall(function() activeTween:Cancel() end) end
    activeTween = TS:Create(r, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = targetCF })
    activeTween:Play()
end

--// Quest & Island Database (Fixes wrong island & not accepting quest) [Grade B]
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

local function checkAndAcceptQuest(qName, qLvl, qPos, mobName)
    if not Cfg.accept_quests or not qName then return end
    local main = LP.PlayerGui:FindFirstChild("Main")
    local qGui = main and main:FindFirstChild("Quest")
    if qGui and qGui.Visible then
        local title = qGui:FindFirstChild("Container") and qGui.Container:FindFirstChild("QuestTitle")
            and qGui.Container.QuestTitle:FindFirstChild("Title")
        if title and mobName and title.Text:find(mobName, 1, true) then return end
        commF("AbandonQuest")
    end
    if qPos and hrp() and (hrp().Position - qPos.Position).Magnitude > 22 then
        tweenTo(qPos)
        return
    end
    commF("StartQuest", qName, qLvl)
end

--// Server Hop Engine (RealKid Hub style)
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

local function hopServer(mode)
    notify("Đang quét server (" .. mode .. ")...")
    local candidates, cursor = {}, nil
    for _ = 1, 3 do
        local page = fetchServers(cursor)
        if not page or not page.data then break end
        for _, s in ipairs(page.data) do
            if s.id and not visitedServers[s.id] and tonumber(s.playing or 0) < tonumber(s.maxPlayers or 12) then
                table.insert(candidates, s)
            end
        end
        cursor = page.nextPageCursor
        if not cursor or #candidates >= 25 then break end
    end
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

--// Combat, Equip & Fast Attack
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

local Actions = {
    copy_discord = function() if setclipboard then setclipboard("https://discord.gg/phantomhub") end notify("Đã copy link Discord!") end,
    rejoin_server = function() TpS:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end,
    random_hop = function() hopServer("random") end,
    lowest_player_hop = function() hopServer("lowest_player") end,
    lowest_ping_hop = function() hopServer("lowest_ping") end,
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
    { id = "hop_farm", name = "Hop Farm", sec = {{ title = "Hop Farm", items = { B("open_hop_menu", "Open Menu Hop Farm", "Mở Menu Hop Farm"), T("auto_open_hop_menu", "Auto Open Menu Hop Farm", "Tự mở khi vào game") }}}},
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

--// GUI: Outer Transparent Glass Border + Top-Left Orca Logo + Separated Sidebar/Content (Ref: image_da27a0.png)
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

-- Resolve Orca Logo Asset (supports local PhantomHub_Logo.png via getcustomasset + built-in crimson emblem fallback)
local LogoAssetId = ""
if getcustomasset and isfile then
    if isfile("PhantomHub_Logo.png") then
        pcall(function() LogoAssetId = getcustomasset("PhantomHub_Logo.png") end)
    elseif Cfg.logo_url and #Cfg.logo_url > 10 and writefile and req then
        pcall(function()
            local r = req({ Url = Cfg.logo_url, Method = "GET" })
            if r and r.Body then writefile("PhantomHub_Logo.png", r.Body); LogoAssetId = getcustomasset("PhantomHub_Logo.png") end
        end)
    end
end

local function buildOrcaBadge(parent, sizePx)
    local badge = mk("Frame", {
        Size = UDim2.fromOffset(sizePx, sizePx), BackgroundColor3 = Color3.fromRGB(14, 10, 13), BorderSizePixel = 0
    }, parent)
    corner(badge, sizePx)
    stroke(badge, Color3.fromRGB(239, 68, 68), 2, 0.05)
    mk("UIGradient", {
        Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 12, 18)), ColorSequenceKeypoint.new(1, Color3.fromRGB(10, 8, 10)) }),
        Rotation = 135
    }, badge)
    if LogoAssetId ~= "" then
        local img = mk("ImageLabel", { Size = UDim2.fromScale(0.92, 0.92), Position = UDim2.fromScale(0.04, 0.04), BackgroundTransparency = 1, Image = LogoAssetId, ScaleType = Enum.ScaleType.Fit }, badge)
        corner(img, sizePx)
    else
        -- Crisp built-in Orca/Crimson ring emblem when PNG isn't in executor workspace
        local ring = mk("Frame", { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12), BackgroundTransparency = 1 }, badge)
        corner(ring, sizePx)
        stroke(ring, Color3.fromRGB(248, 113, 113), 1.4, 0.35)
        mk("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack,
            TextSize = math.floor(sizePx * 0.42), TextColor3 = Color3.fromRGB(248, 113, 113), Text = "PH"
        }, badge)
    end
    return badge
end

-- Outer Transparent Glass Frame (matching RealKid Hub border)
local Win = mk("Frame", {
    Name = "HubWindow", Size = UDim2.fromOffset(740, 470), Position = UDim2.new(0.5, -370, 0.5, -235),
    BackgroundColor3 = Color3.fromRGB(16, 14, 17), BackgroundTransparency = 0.62, Active = true, Draggable = true
}, ScreenGui)
corner(Win, 14)
stroke(Win, Color3.fromRGB(220, 38, 38), 1.4, 0.25)

-- Transparent Top Header with Top-Left Logo + Centered Title
local Header = mk("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1 }, Win)
local HLogo = buildOrcaBadge(Header, 30)
HLogo.Position = UDim2.fromOffset(10, 6)
mk("TextLabel", {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, RichText = true,
    Font = Enum.Font.GothamBold, TextSize = 15,
    Text = '<font color="#ef4444">Phantom Hub</font> <font color="#f4f4f5">: Blox Fruits</font>'
}, Header)

-- Body Split with 8px gap so transparent outer border shows between Sidebar & Content
local Body = mk("Frame", { Size = UDim2.new(1, -16, 1, -50), Position = UDim2.fromOffset(8, 42), BackgroundTransparency = 1 }, Win)

local Sidebar = mk("Frame", { Size = UDim2.new(0, 184, 1, 0), BackgroundColor3 = Color3.fromRGB(12, 11, 13), BackgroundTransparency = 0.08 }, Body)
corner(Sidebar, 10)
stroke(Sidebar, Color3.fromRGB(64, 64, 74), 1, 0.25)

local SearchBox = mk("TextBox", {
    Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Color3.fromRGB(30, 27, 33), TextColor3 = Color3.fromRGB(244, 244, 245),
    PlaceholderText = "Search section or Func", PlaceholderColor3 = Color3.fromRGB(161, 161, 170),
    Font = Enum.Font.Gotham, TextSize = 12, Text = "", ClearTextOnFocus = false
}, Sidebar)
corner(SearchBox, 8)
stroke(SearchBox, Color3.fromRGB(64, 64, 74), 1, 0.2)

local TabList = mk("ScrollingFrame", {
    Size = UDim2.new(1, -8, 1, -46), Position = UDim2.fromOffset(4, 42),
    BackgroundTransparency = 1, ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()
}, Sidebar)
mk("UIListLayout", { Padding = UDim.new(0, 2) }, TabList)

local ContentWrap = mk("Frame", {
    Size = UDim2.new(1, -192, 1, 0), Position = UDim2.fromOffset(192, 0),
    BackgroundColor3 = Color3.fromRGB(14, 12, 15), BackgroundTransparency = 0.1
}, Body)
corner(ContentWrap, 10)
stroke(ContentWrap, Color3.fromRGB(64, 64, 74), 1, 0.25)

local TabTitleLbl = mk("TextLabel", {
    Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 6),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14,
    TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = "Discord"
}, ContentWrap)

local ContentScroll = mk("ScrollingFrame", {
    Size = UDim2.new(1, -14, 1, -40), Position = UDim2.fromOffset(7, 36),
    BackgroundTransparency = 1, ScrollBarThickness = 4, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()
}, ContentWrap)
mk("UIListLayout", { Padding = UDim.new(0, 10) }, ContentScroll)

-- Toast Notification
local ToastLbl = mk("TextLabel", {
    Size = UDim2.fromOffset(290, 34), Position = UDim2.new(1, -306, 1, -48),
    BackgroundColor3 = Color3.fromRGB(15, 23, 42), TextColor3 = Color3.fromRGB(244, 244, 245),
    Font = Enum.Font.GothamMedium, TextSize = 12, Visible = false, TextWrapped = true
}, ScreenGui)
corner(ToastLbl, 8)
stroke(ToastLbl, Color3.fromRGB(220, 38, 38), 1.5)
_G.PhantomNotify = function(msg)
    ToastLbl.Text = "  " .. tostring(msg)
    ToastLbl.Visible = true
    task.delay(2.5, function() ToastLbl.Visible = false end)
end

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
            corner(card, 10)
            stroke(card, Color3.fromRGB(52, 52, 60), 1, 0.2)
            mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, card)
            mk("UIListLayout", { Padding = UDim.new(0, 6) }, card)

            mk("TextLabel", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Color3.fromRGB(244, 244, 245), Text = sec.title }, card)
            local div = mk("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.fromRGB(239, 68, 68), BorderSizePixel = 0 }, card)
            mk("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.9) }) }, div)

            for _, it in ipairs(matched) do
                if it.t == "info" or it.t == "chk" then
                    local lbl = mk("TextLabel", {
                        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                        BackgroundColor3 = Color3.fromRGB(25, 23, 28), TextColor3 = Color3.fromRGB(226, 232, 240),
                        Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
                        Text = it.t == "chk" and "Checking Farm..." or it.text
                    }, card)
                    corner(lbl, 8)
                    mk("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, lbl)
                    if it.id then InfoRefs[it.id] = lbl end
                elseif it.t == "btn" or it.t == "tgl" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, it.sub and 48 or 36), BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8)
                    mk("TextLabel", {
                        Size = UDim2.new(1, -90, 0, 18), Position = UDim2.fromOffset(10, it.sub and 6 or 9),
                        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12.5,
                        TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left, Text = it.label
                    }, row)
                    if it.sub then
                        mk("TextLabel", {
                            Size = UDim2.new(1, -90, 0, 16), Position = UDim2.fromOffset(10, 24),
                            BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11,
                            TextColor3 = Color3.fromRGB(161, 161, 170), TextXAlignment = Enum.TextXAlignment.Left, Text = it.sub, TextTruncate = Enum.TextTruncate.AtEnd
                        }, row)
                    end
                    if it.t == "btn" then
                        local btn = mk("TextButton", {
                            Size = UDim2.fromOffset(72, 26), Position = UDim2.new(1, -82, 0.5, -13),
                            BackgroundColor3 = Color3.fromRGB(220, 38, 38), TextColor3 = Color3.new(1, 1, 1),
                            Font = Enum.Font.GothamBold, TextSize = 12, Text = "Click"
                        }, row)
                        corner(btn, 7)
                        btn.MouseButton1Click:Connect(function()
                            if Actions[it.id] then task.spawn(Actions[it.id]) else notify("Thực thi: " .. it.label) end
                        end)
                    else
                        local box = mk("TextButton", {
                            Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -34, 0.5, -11),
                            BackgroundColor3 = Cfg[it.id] and Color3.fromRGB(220, 38, 38) or Color3.fromRGB(15, 23, 42),
                            Text = Cfg[it.id] and "✓" or "", TextColor3 = Color3.new(1, 1, 1), Font = Enum.Font.GothamBold, TextSize = 14
                        }, row)
                        corner(box, 5)
                        stroke(box, Color3.fromRGB(220, 38, 38), 1.5)
                        box.MouseButton1Click:Connect(function()
                            Cfg[it.id] = not Cfg[it.id]
                            box.BackgroundColor3 = Cfg[it.id] and Color3.fromRGB(220, 38, 38) or Color3.fromRGB(15, 23, 42)
                            box.Text = Cfg[it.id] and "✓" or ""
                            saveCfg()
                            if not isFarmingActive() then stopTween() end
                            if it.id == "low_cpu" and Cfg[it.id] then Actions.low_cpu() end
                        end)
                    end
                elseif it.t == "drp" then
                    local row = mk("Frame", { Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(25, 23, 28) }, card)
                    corner(row, 8); mk("UIListLayout", {}, row)
                    local head = mk("TextButton", {
                        Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12.5,
                        TextColor3 = Color3.fromRGB(244, 244, 245), TextXAlignment = Enum.TextXAlignment.Left,
                        Text = "  " .. it.label .. ": " .. tostring(Cfg[it.id] or it.opts[1])
                    }, row)
                    local menu = mk("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, row)
                    mk("UIListLayout", { Padding = UDim.new(0, 2) }, menu)
                    for _, opt in ipairs(it.opts) do
                        local ob = mk("TextButton", {
                            Size = UDim2.new(1, -12, 0, 24), BackgroundColor3 = Color3.fromRGB(34, 30, 36),
                            TextColor3 = Color3.fromRGB(226, 232, 240), Font = Enum.Font.Gotham, TextSize = 12, Text = "  " .. opt, TextXAlignment = Enum.TextXAlignment.Left
                        }, menu)
                        corner(ob, 5)
                        ob.MouseButton1Click:Connect(function()
                            Cfg[it.id] = opt; head.Text = "  " .. it.label .. ": " .. opt; menu.Visible = false; saveCfg()
                        end)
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
    local tb = mk("TextButton", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        TextColor3 = tab.id == ActiveTabId and Color3.new(1, 1, 1) or Color3.fromRGB(203, 213, 225),
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Text = "   " .. tab.name
    }, row)
    TabButtons[tab.id] = { row = row, bar = bar, tb = tb }
    tb.MouseButton1Click:Connect(function()
        ActiveTabId = tab.id
        for id, o in pairs(TabButtons) do
            local act = id == ActiveTabId
            o.row.BackgroundTransparency = act and 0.85 or 1
            o.bar.Visible = act
            o.tb.TextColor3 = act and Color3.new(1, 1, 1) or Color3.fromRGB(203, 213, 225)
        end
        renderContent()
    end)
end
SearchBox:GetPropertyChangedSignal("Text"):Connect(renderContent)
renderContent()

--// Circular Orca Toggle Button + Ctrl Keybind (LeftControl / RightControl)
local function toggleHub(force)
    Win.Visible = (force ~= nil) and force or (not Win.Visible)
end
_G.PhantomHubToggle = toggleHub

local ToggleWrap = mk("Frame", {
    Name = "PhantomOrcaToggle", Size = UDim2.fromOffset(44, 44),
    Position = UDim2.new(0, 14, 0.5, -22), BackgroundTransparency = 1, Active = true, Draggable = true, ZIndex = 60
}, ScreenGui)
buildOrcaBadge(ToggleWrap, 44)
local ToggleHit = mk("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 65 }, ToggleWrap)
ToggleHit.MouseButton1Click:Connect(function() toggleHub() end)

UIS.InputBegan:Connect(function(inp, gp)
    if not gp and (inp.KeyCode == Enum.KeyCode.LeftControl or inp.KeyCode == Enum.KeyCode.RightControl) then
        toggleHub()
    end
end)

--// Runtime Loops (Anti-AFK, Anti-Sea-Dive Stepped Lock, Farm + Quest + Island Fallback, ESP)
LP.Idled:Connect(function()
    if Cfg.anti_afk then pcall(function() VU:CaptureController(); VU:ClickButton2(Vector2.new()) end) end
end)

RunS.Stepped:Connect(function()
    local c, r, h = char(), hrp(), hum()
    if not c or not r or not h then return end
    local active = isFarmingActive()
    if Cfg.noclip or active then
        for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end
    end
    if active then
        setBodyLock(true)
        if r.Position.Y < 4 and not Cfg.auto_farm_sea_event then
            r.CFrame = CFrame.new(r.Position.X, 18, r.Position.Z)
        end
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

-- Main Farm Loop (Level / Bones / Cake / Boss / Nearest + Quest + Island Streaming Fallback)
task.spawn(function()
    while task.wait(0.15) do
        if hasRareDrop() then
            stopTween()
        elseif Cfg.auto_travel then
            local cf = ISLANDS[Cfg.select_island or "Castle on the Sea"]
            if cf then tweenTo(cf) end
        elseif Cfg.auto_farm or Cfg.auto_farm_nearest or Cfg.auto_farm_boss then
            local r = hrp()
            local enemies = workspace:FindFirstChild("Enemies")
            if r and enemies then
                local qName, qLvl, qMob, qPos, mPos
                if Cfg.auto_farm then
                    local mode = Cfg.choose_farm_target or "Level"
                    if mode == "Bones" and Sea3 then
                        qName, qLvl, qMob, qPos, mPos = "HauntedQuest1", 1, "Reborn Skeleton", CFrame.new(-9479, 142, 5566), CFrame.new(-9506, 172, 6117)
                    elseif mode == "Cake Prince" and Sea3 then
                        qName, qLvl, qMob, qPos, mPos = "CakeQuest1", 1, "Cookie Crafter", CFrame.new(-2021, 38, -12028), CFrame.new(-2150, 70, -12100)
                    else
                        qName, qLvl, qMob, qPos, mPos = getLevelQuest()
                    end
                    checkAndAcceptQuest(qName, qLvl, qPos, qMob)
                end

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
                    tweenTo(best.HumanoidRootPart.CFrame * CFrame.new(0, math.max(tonumber(Cfg.farm_height) or 30, 12), 0))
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
                    if Cfg.fast_attack and bestDist <= 65 then doFastAttack({ best }) end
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
