--[[
    ZEN HUB - ZenHub_Features.lua  (FILE CHỨC NĂNG + KHỞI CHẠY)
    Gộp: Core + ComboShare + AutoCombo + Aimbot + CooldownHUD + CustomComboBuilder
         + AutoMovement + EnemyESP + FruitESP + phần khởi chạy (từ __MAIN__).
    Liên kết UI: dùng getgenv().__ZEN_UI do ZenHub_UI.lua đăng ký.
      - Nếu chưa có, file này tự đọc  ZenHub/ZenHub_UI.lua  từ workspace.
    Chạy file NÀY để mở hub.
]]
local __ZEN_DEFS, __ZEN_CACHE = {}, {}
local function __define(name, fn) __ZEN_DEFS[name] = fn end
local function __require(name)
    local c = __ZEN_CACHE[name]
    if c == nil then
        local def = __ZEN_DEFS[name]
        if not def then error("Module not bundled: " .. tostring(name)) end
        c = def()
        __ZEN_CACHE[name] = c
    end
    return c
end

-- ======================================================================
-- MODULE: Core
-- ======================================================================
__define("Core", function()
--[[
    ZEN ROBLOX GUI HUB - Core.lua
    Trách nhiệm: Quản lý trạng thái ứng dụng, vòng đời (lifecycle), cleanup kết nối/task/instance
    (idempotent), lưu/tải cấu hình JSON an toàn và ghi nhận lỗi runtime cho Diagnostics.
]]

local Core = {}

Core.Version = "1.0.0-final"
Core.ConfigVersion = 1
Core.Folder = "ZenHub"
Core.ConfigPath = "ZenHub/config.json"

Core.DefaultConfig = {
    ConfigVersion = 1,
    Theme = "ZenDarkGlass",
    AccentPreset = "CyanPurple",
    Transparent = true,
    TransparencyValue = 0.15,
    AnimationsEnabled = true,
    UIScale = 1.0,
    ToggleKey = "LeftControl",
    Notes = "",
}

Core.State = {
    Initialized = false,
    StartTime = os.clock(),
    Window = nil,
    WindUI = nil,
    ActiveTab = "Dashboard",
    Config = {},
    ModuleStatus = {},
    Errors = {},
    Connections = {},
    CleanupCallbacks = {},
    Tasks = {},
    OwnedInstances = {},
    Disposed = false,
}

local function deepCopy(tbl)
    local copy = {}
    for k, v in pairs(tbl) do
        if type(v) == "table" then
            copy[k] = deepCopy(v)
        else
            copy[k] = v
        end
    end
    return copy
end

function Core.LogError(source, err)
    local entry = {
        time = os.date("%H:%M:%S"),
        source = tostring(source or "Unknown"),
        message = tostring(err),
    }
    table.insert(Core.State.Errors, entry)
    warn(string.format("[ZenHub][%s] %s", entry.source, entry.message))
end

function Core.SafeCall(source, fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok then
        Core.LogError(source, res)
        return false, res
    end
    return true, res
end

function Core.SetModuleStatus(name, ok, detail)
    Core.State.ModuleStatus[name] = {
        ok = ok,
        detail = detail or (ok and "Loaded" or "Failed"),
        updatedAt = os.date("%H:%M:%S"),
    }
end

function Core.Connect(signal, fn)
    if Core.State.Disposed then
        return nil
    end
    if STATE and type(STATE.connect) == "function" then
        local conn = STATE.connect(signal, fn)
        table.insert(Core.State.Connections, conn)
        return conn
    end
    local conn = signal:Connect(fn)
    table.insert(Core.State.Connections, conn)
    return conn
end

function Core.SpawnTask(fn)
    if Core.State.Disposed then
        return nil
    end
    local thread = task.spawn(fn)
    table.insert(Core.State.Tasks, thread)
    return thread
end

function Core.TrackInstance(inst)
    if typeof(inst) == "Instance" then
        for _, existing in ipairs(Core.State.OwnedInstances) do
            if existing == inst then
                return inst
            end
        end
        table.insert(Core.State.OwnedInstances, inst)
    end
    return inst
end

function Core.SnapshotGuiRoot()
    local snapshot = {}
    local hui = type(gethui) == "function" and gethui() or nil
    if hui then
        for _, child in ipairs(hui:GetChildren()) do
            snapshot[child] = true
        end
    end
    return snapshot
end

function Core.CaptureNewGuiInstances(beforeSnapshot)
    local hui = type(gethui) == "function" and gethui() or nil
    if not hui or type(beforeSnapshot) ~= "table" then
        return 0
    end
    local count = 0
    for _, child in ipairs(hui:GetChildren()) do
        if not beforeSnapshot[child] and child:IsA("ScreenGui") and (child.Name == "ZenAutoComboUI" or child.Name == "Rayfield" or string.sub(child.Name, 1, 6) == "WindUI") then
            Core.TrackInstance(child)
            count += 1
        end
    end
    return count
end

function Core.OnCleanup(fn)
    if type(fn) ~= "function" then
        return
    end
    table.insert(Core.State.CleanupCallbacks, fn)
    if STATE and type(STATE.onCleanup) == "function" then
        STATE.onCleanup(fn)
    end
end

function Core.EnsureFolder()
    if type(isfolder) == "function" and type(makefolder) == "function" then
        if not isfolder(Core.Folder) then
            makefolder(Core.Folder)
        end
        return true
    end
    return false
end

local HttpService = game:GetService("HttpService")

local function jsonEncode(tbl)
    if json and type(json.encodePretty) == "function" then
        return json.encodePretty(tbl)
    end
    return HttpService:JSONEncode(tbl)
end

local function jsonDecode(raw)
    if json and type(json.decodeSafe) == "function" then
        local ok, decoded, err = json.decodeSafe(raw)
        if not ok then
            error(err or "Invalid JSON")
        end
        return decoded
    end
    return HttpService:JSONDecode(raw)
end

function Core.BackupFile(path)
    if type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function" then
        if isfile(path) then
            local okRead, content = pcall(readfile, path)
            if okRead and type(content) == "string" and #content > 0 then
                pcall(writefile, path .. ".bak", content)
                return true
            end
        end
    end
    return false
end

function Core.SafeReadJson(path, fallback)
    Core.EnsureFolder()
    if type(isfile) == "function" and type(readfile) == "function" and isfile(path) then
        local okRead, raw = pcall(readfile, path)
        if okRead and type(raw) == "string" and #raw > 0 then
            local okDec, decoded = pcall(jsonDecode, raw)
            if okDec and type(decoded) == "table" then
                return true, decoded
            else
                Core.LogError("Core.SafeReadJson:" .. path, tostring(decoded or "Invalid JSON"))
            end
        elseif not okRead then
            Core.LogError("Core.SafeReadJson:" .. path, tostring(raw))
        end
    end
    return false, fallback
end

function Core.SafeWriteJson(path, tbl)
    Core.EnsureFolder()
    if type(writefile) ~= "function" then
        return false
    end
    local okEnc, encoded = pcall(jsonEncode, tbl)
    if not okEnc or type(encoded) ~= "string" then
        Core.LogError("Core.SafeWriteJson:" .. path, tostring(encoded))
        return false
    end
    Core.BackupFile(path)
    local okWrite, writeErr = pcall(writefile, path, encoded)
    if not okWrite then
        Core.LogError("Core.SafeWriteJson:" .. path, tostring(writeErr))
        return false
    end
    return true
end

function Core.LoadConfig()
    local cfg = deepCopy(Core.DefaultConfig)
    local ok, decoded = Core.SafeReadJson(Core.ConfigPath, nil)
    if ok and type(decoded) == "table" then
        for k, v in pairs(decoded) do
            if cfg[k] ~= nil then
                cfg[k] = v
            end
        end
        -- Migrate older config versions safely
        if type(decoded.ConfigVersion) ~= "number" or decoded.ConfigVersion < Core.ConfigVersion then
            cfg.ConfigVersion = Core.ConfigVersion
        end
    end

    Core.State.Config = cfg
    return cfg
end

function Core.SaveConfig()
    Core.State.Config.ConfigVersion = Core.ConfigVersion
    return Core.SafeWriteJson(Core.ConfigPath, Core.State.Config)
end

function Core.ResetConfig()
    Core.State.Config = deepCopy(Core.DefaultConfig)
    return Core.SaveConfig()
end

function Core.CountOwnedAlive()
    local alive = 0
    for _, inst in ipairs(Core.State.OwnedInstances) do
        if typeof(inst) == "Instance" and inst.Parent ~= nil then
            alive += 1
        end
    end
    return alive
end

function Core.Cleanup(waitForAnimation)
    if Core.State.Disposed then
        return
    end
    Core.State.Disposed = true

    -- 1. Cancel tracked tasks
    for _, thread in ipairs(Core.State.Tasks) do
        pcall(function()
            if type(task.cancel) == "function" then
                task.cancel(thread)
            end
        end)
    end
    Core.State.Tasks = {}

    -- 2. Disconnect tracked connections
    for _, conn in ipairs(Core.State.Connections) do
        pcall(function()
            if conn and conn.Disconnect then
                conn:Disconnect()
            end
        end)
    end
    Core.State.Connections = {}

    -- 3. Run registered cleanup callbacks
    for _, fn in ipairs(Core.State.CleanupCallbacks) do
        pcall(fn)
    end
    Core.State.CleanupCallbacks = {}

    -- 4. Destroy UI Library (ZenUI / Window)
    if Core.State.Window and type(Core.State.Window.Destroy) == "function" then
        pcall(function()
            Core.State.Window:Destroy()
        end)
    end
    if Core.State.WindUI then
        if type(Core.State.WindUI.Unload) == "function" then
            pcall(function() Core.State.WindUI:Unload() end)
        elseif type(Core.State.WindUI.Destroy) == "function" then
            pcall(function() Core.State.WindUI:Destroy() end)
        end
    end
    if Core.State.Library and Core.State.Library ~= Core.State.WindUI then
        if type(Core.State.Library.Destroy) == "function" then
            pcall(function() Core.State.Library:Destroy() end)
        end
    end
    Core.State.Window = nil
    Core.State.WindUI = nil
    Core.State.Library = nil

    -- 5. Bounded wait for WindUI close animation, then fallback destroy ONLY owned instances
    if waitForAnimation ~= false then
        local maxSteps = 16 -- max 0.8s
        for _ = 1, maxSteps do
            if Core.CountOwnedAlive() == 0 then
                break
            end
            task.wait(0.05)
        end
    end

    for _, inst in ipairs(Core.State.OwnedInstances) do
        pcall(function()
            if typeof(inst) == "Instance" and inst.Parent ~= nil then
                inst:Destroy()
            end
        end)
    end
    Core.State.OwnedInstances = {}
    Core.State.Initialized = false
end

return Core
end)

-- ======================================================================
-- MODULE: ComboShare
-- ======================================================================
__define("ComboShare", function()
--[[
    ZEN HUB - ComboShare.lua
    Trách nhiệm: Mã hóa & giải mã cấu hình Slot Combo thành mã chia sẻ ngắn gọn (ZEN1-...)
    sử dụng Binary Encoding + CRC16-CCITT + Base64URL (Offline, không cần server, không loadstring).
]]

local ComboShare = {}

ComboShare.PREFIX = "ZEN1-"
ComboShare.FORMAT_VERSION = 1
ComboShare.MAX_CODE_LEN = 2048
ComboShare.MAX_BLOCKS = 32
ComboShare.MAX_NAME_BYTES = 64

local B64URL_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local B64URL_MAP = {}
for i = 1, #B64URL_ALPHABET do
    B64URL_MAP[string.byte(B64URL_ALPHABET, i)] = i - 1
end

local WEAPON_LIST = { "Melee", "Fruit", "Sword", "Gun" }
local SKILL_LIST = { "M1", "Z", "X", "C", "V", "F" }
local BACKUP_LIST = {
    "Không Có",
    "Melee:Z",
    "Melee:X",
    "Melee:C",
    "Fruit:Z",
    "Fruit:X",
    "Sword:Z",
    "Sword:X",
    "Gun:Z",
    "Gun:X",
}

local function indexOf(list, val)
    for idx, item in ipairs(list) do
        if item == val then
            return idx - 1
        end
    end
    return 0
end

local function crc16(bytes, len)
    local crc = 0xFFFF
    for i = 1, len do
        crc = bit32.bxor(crc, bit32.lshift(bytes[i], 8))
        for _ = 1, 8 do
            if bit32.band(crc, 0x8000) ~= 0 then
                crc = bit32.band(bit32.bxor(bit32.lshift(crc, 1), 0x1021), 0xFFFF)
            else
                crc = bit32.band(bit32.lshift(crc, 1), 0xFFFF)
            end
        end
    end
    return crc
end

local function base64UrlEncode(bytes)
    local out = {}
    local n = #bytes
    local i = 1
    while i <= n do
        local b1 = bytes[i]
        local b2 = bytes[i + 1]
        local b3 = bytes[i + 2]
        local v = bit32.lshift(b1, 16) + bit32.lshift(b2 or 0, 8) + (b3 or 0)

        local c1 = bit32.band(bit32.rshift(v, 18), 63) + 1
        local c2 = bit32.band(bit32.rshift(v, 12), 63) + 1
        table.insert(out, string.sub(B64URL_ALPHABET, c1, c1))
        table.insert(out, string.sub(B64URL_ALPHABET, c2, c2))

        if b2 ~= nil then
            local c3 = bit32.band(bit32.rshift(v, 6), 63) + 1
            table.insert(out, string.sub(B64URL_ALPHABET, c3, c3))
        end
        if b3 ~= nil then
            local c4 = bit32.band(v, 63) + 1
            table.insert(out, string.sub(B64URL_ALPHABET, c4, c4))
        end
        i += 3
    end
    return table.concat(out)
end

local function base64UrlDecode(str)
    if type(str) ~= "string" or #str < 2 then
        return false, "Mã quá ngắn"
    end
    local rem = #str % 4
    if rem == 1 then
        return false, "Độ dài mã không hợp lệ"
    end
    local out = {}
    local len = #str
    local i = 1
    while i <= len do
        local v1 = B64URL_MAP[string.byte(str, i)]
        local v2 = B64URL_MAP[string.byte(str, i + 1)]
        if v1 == nil or v2 == nil then
            return false, "Mã chứa ký tự không hợp lệ"
        end
        local b3ch = (i + 2 <= len) and string.byte(str, i + 2) or nil
        local b4ch = (i + 3 <= len) and string.byte(str, i + 3) or nil
        local v3 = b3ch and B64URL_MAP[b3ch] or nil
        local v4 = b4ch and B64URL_MAP[b4ch] or nil
        if (b3ch and v3 == nil) or (b4ch and v4 == nil) then
            return false, "Mã chứa ký tự không hợp lệ"
        end

        local v = bit32.lshift(v1, 18)
            + bit32.lshift(v2, 12)
            + (v3 and bit32.lshift(v3, 6) or 0)
            + (v4 or 0)

        table.insert(out, bit32.band(bit32.rshift(v, 16), 0xFF))
        if v3 ~= nil then
            table.insert(out, bit32.band(bit32.rshift(v, 8), 0xFF))
        end
        if v4 ~= nil then
            table.insert(out, bit32.band(v, 0xFF))
        end
        i += 4
    end
    return true, out
end

local function trimUtf8Bytes(str, maxBytes)
    local s = tostring(str or "")
    if #s <= maxBytes then
        return s
    end
    local cut = string.sub(s, 1, maxBytes)
    -- Tránh cắt giữa ký tự UTF-8 đa byte
    while #cut > 0 do
        local lastByte = string.byte(cut, #cut)
        if lastByte < 0x80 or lastByte >= 0xC0 then
            break
        end
        cut = string.sub(cut, 1, #cut - 1)
    end
    if #cut > 0 and string.byte(cut, #cut) >= 0xC0 then
        cut = string.sub(cut, 1, #cut - 1)
    end
    return cut
end

function ComboShare.Encode(slot)
    if type(slot) ~= "table" then
        return false, "Dữ liệu combo không hợp lệ"
    end
    local blocks = type(slot.Blocks) == "table" and slot.Blocks or {}
    if #blocks == 0 then
        return false, "Slot hiện tại chưa có khối chiêu nào để chia sẻ"
    end
    if #blocks > ComboShare.MAX_BLOCKS then
        return false, string.format("Vượt quá giới hạn tối đa %d khối chiêu", ComboShare.MAX_BLOCKS)
    end

    local bytes = {}
    table.insert(bytes, ComboShare.FORMAT_VERSION)

    local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions or {}
    local extraMask = (extra.SoruAim and 1 or 0)
        + (extra.RaceV3 and 2 or 0)
        + (extra.BlockM1 and 4 or 0)
    table.insert(bytes, extraMask)

    local cleanName = trimUtf8Bytes(slot.Name or "Shared Combo", ComboShare.MAX_NAME_BYTES)
    table.insert(bytes, #cleanName)
    for i = 1, #cleanName do
        table.insert(bytes, string.byte(cleanName, i))
    end

    table.insert(bytes, #blocks)
    for _, blk in ipairs(blocks) do
        local b = type(blk) == "table" and blk or {}
        local enabledBit = (b.Enabled ~= false) and 1 or 0
        local modeBit = (b.Mode == "HOLD") and 1 or 0
        local weaponIdx = indexOf(WEAPON_LIST, b.Weapon)
        local skillIdx = indexOf(SKILL_LIST, b.Skill)
        local byte1 = bit32.lshift(enabledBit, 7)
            + bit32.lshift(modeBit, 6)
            + bit32.lshift(bit32.band(weaponIdx, 3), 4)
            + bit32.band(skillIdx, 15)

        local jumps = math.clamp(math.floor((tonumber(b.Jumps) or 0) + 0.5), 0, 3)
        local backupIdx = indexOf(BACKUP_LIST, b.Backup)
        local soruBit = (b.soruAim == true or b.SoruAim == true) and 1 or 0
        local v3Bit = (b.raceV3 == true or b.RaceV3 == true) and 1 or 0
        local byte2 = bit32.lshift(jumps, 6)
            + bit32.lshift(bit32.band(backupIdx, 15), 2)
            + bit32.lshift(soruBit, 1)
            + v3Bit

        local m1Bit = (b.m1 == true or b.M1 == true) and 1 or 0
        local holdTenths = math.clamp(math.floor((tonumber(b.Hold) or 0.5) * 10 + 0.5), 1, 30)
        local byte3 = bit32.lshift(m1Bit, 7) + bit32.band(holdTenths, 127)

        local delayCentisec = math.clamp(math.floor((tonumber(b.Delay) or 0.08) * 100 + 0.5), 2, 150)

        table.insert(bytes, byte1)
        table.insert(bytes, byte2)
        table.insert(bytes, byte3)
        table.insert(bytes, delayCentisec)
    end

    local sum = crc16(bytes, #bytes)
    table.insert(bytes, bit32.band(bit32.rshift(sum, 8), 0xFF))
    table.insert(bytes, bit32.band(sum, 0xFF))

    local code = ComboShare.PREFIX .. base64UrlEncode(bytes)
    if #code > ComboShare.MAX_CODE_LEN then
        return false, "Mã chia sẻ vượt quá độ dài cho phép"
    end
    return true, code
end

function ComboShare.Decode(rawInput)
    if type(rawInput) ~= "string" then
        return false, "Mã chia sẻ không hợp lệ"
    end
    local trimmed = (rawInput:gsub("%s+", ""))
    if #trimmed == 0 then
        return false, "Chưa nhập mã chia sẻ"
    end
    if #trimmed > ComboShare.MAX_CODE_LEN then
        return false, string.format("Mã quá dài (tối đa %d ký tự)", ComboShare.MAX_CODE_LEN)
    end
    if string.sub(trimmed, 1, #ComboShare.PREFIX) ~= ComboShare.PREFIX then
        return false, "Mã phải bắt đầu bằng " .. ComboShare.PREFIX
    end

    local payloadStr = string.sub(trimmed, #ComboShare.PREFIX + 1)
    local okB64, bytesOrErr = base64UrlDecode(payloadStr)
    if not okB64 then
        return false, bytesOrErr
    end
    local bytes = bytesOrErr
    if #bytes < 7 then
        return false, "Mã bị thiếu dữ liệu"
    end

    local payloadLen = #bytes - 2
    local expectedCrc = bit32.lshift(bytes[payloadLen + 1], 8) + bytes[payloadLen + 2]
    local actualCrc = crc16(bytes, payloadLen)
    if expectedCrc ~= actualCrc then
        return false, "Checksum không khớp (mã sai hoặc đã bị sửa)"
    end

    local pos = 1
    local version = bytes[pos]
    pos += 1
    if version ~= ComboShare.FORMAT_VERSION then
        return false, "Phiên bản mã không được hỗ trợ"
    end

    local extraMask = bytes[pos]
    pos += 1
    local nameLen = bytes[pos]
    pos += 1
    if nameLen > ComboShare.MAX_NAME_BYTES or (pos + nameLen) > payloadLen then
        return false, "Tên combo trong mã không hợp lệ"
    end

    local nameChars = {}
    for i = 1, nameLen do
        table.insert(nameChars, string.char(bytes[pos + i - 1]))
    end
    pos += nameLen

    local blockCount = bytes[pos]
    pos += 1
    if blockCount == 0 or blockCount > ComboShare.MAX_BLOCKS then
        return false, "Số lượng khối chiêu không hợp lệ"
    end
    if (pos + blockCount * 4 - 1) ~= payloadLen then
        return false, "Dữ liệu khối chiêu bị thiếu hoặc dư byte"
    end

    local blocks = {}
    for _ = 1, blockCount do
        local byte1 = bytes[pos]
        local byte2 = bytes[pos + 1]
        local byte3 = bytes[pos + 2]
        local byte4 = bytes[pos + 3]
        pos += 4

        local enabled = bit32.band(bit32.rshift(byte1, 7), 1) == 1
        local mode = (bit32.band(bit32.rshift(byte1, 6), 1) == 1) and "HOLD" or "CHẠM"
        local weaponIdx = bit32.band(bit32.rshift(byte1, 4), 3) + 1
        local skillIdx = bit32.band(byte1, 15) + 1

        local jumps = bit32.band(bit32.rshift(byte2, 6), 3)
        local backupIdx = bit32.band(bit32.rshift(byte2, 2), 15) + 1
        local soruAim = bit32.band(bit32.rshift(byte2, 1), 1) == 1
        local raceV3 = bit32.band(byte2, 1) == 1

        local m1 = bit32.band(bit32.rshift(byte3, 7), 1) == 1
        local holdSec = math.clamp(bit32.band(byte3, 127) / 10, 0.1, 3.0)
        local delaySec = math.clamp(byte4 / 100, 0.02, 1.50)

        table.insert(blocks, {
            Enabled = enabled,
            Mode = mode,
            Hold = holdSec,
            Weapon = WEAPON_LIST[weaponIdx] or "Melee",
            Skill = SKILL_LIST[skillIdx] or "Z",
            Jumps = jumps,
            Backup = BACKUP_LIST[backupIdx] or "Không Có",
            Delay = delaySec,
            soruAim = soruAim,
            raceV3 = raceV3,
            m1 = m1,
        })
    end

    local decodedSlot = {
        Name = (#nameChars > 0) and table.concat(nameChars) or "Shared Combo",
        ExtraActions = {
            SoruAim = bit32.band(extraMask, 1) ~= 0,
            RaceV3 = bit32.band(extraMask, 2) ~= 0,
            BlockM1 = bit32.band(extraMask, 4) ~= 0,
        },
        Blocks = blocks,
    }
    return true, decodedSlot
end

function ComboShare.FormatPreview(slot)
    if type(slot) ~= "table" then
        return "Không có dữ liệu", ""
    end
    local blocks = type(slot.Blocks) == "table" and slot.Blocks or {}
    local tokens = {}
    local enabledCount = 0
    for _, b in ipairs(blocks) do
        if type(b) == "table" and b.Enabled ~= false then
            enabledCount += 1
            local w = tostring(b.Weapon or "Melee")
            local s = tostring(b.Skill or "Z")
            local tok = (b.Mode == "HOLD" and s ~= "M1")
                and string.format("%s:%s(%.1fs)", w, s, tonumber(b.Hold) or 0.5)
                or string.format("%s:%s", w, s)
            if (tonumber(b.Jumps) or 0) > 0 then
                tok ..= string.format("[J%d]", tonumber(b.Jumps))
            end
            table.insert(tokens, tok)
        end
    end
    local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions or {}
    local ex = {}
    if extra.SoruAim then table.insert(ex, "Soru") end
    if extra.RaceV3 then table.insert(ex, "V3") end
    if extra.BlockM1 then table.insert(ex, "M1") end
    local exStr = (#ex > 0) and table.concat(ex, ", ") or "Không có"
    local seqStr = (#tokens > 0) and table.concat(tokens, " → ") or "(Trống)"

    local title = string.format("Preview: %s (%d/%d chiêu)", tostring(slot.Name or "Combo"), enabledCount, #blocks)
    local desc = string.format("Hành động phụ: %s\nChuỗi: %s", exStr, seqStr)
    return title, desc
end

function ComboShare.TryCopyClipboard(text)
    local s = tostring(text or "")
    local copyFn = (type(setclipboard) == "function" and setclipboard)
        or (type(toclipboard) == "function" and toclipboard)
        or (type(Clipboard) == "table" and type(Clipboard.set) == "function" and Clipboard.set)
    if copyFn then
        local ok = pcall(copyFn, s)
        return ok == true
    end
    return false
end

function ComboShare.TryPasteClipboard()
    local pasteFn = (type(getclipboard) == "function" and getclipboard)
        or (type(Clipboard) == "table" and type(Clipboard.get) == "function" and Clipboard.get)
    if pasteFn then
        local ok, res = pcall(pasteFn)
        if ok and type(res) == "string" then
            return true, res
        end
    end
    return false, nil
end

return ComboShare
end)

-- ======================================================================
-- MODULE: AutoCombo
-- ======================================================================
__define("AutoCombo", function()
--[[
    ZEN AUTO COMBO - AutoCombo.lua
    Trách nhiệm: Hệ thống Macro Combo (1-Key Toggle) + Target ESP + Pure Silent Aim:
    - KHÔNG BAO GIỜ tự động tung combo. Bấm phím Macro (mặc định F6) lần 1 để chạy combo,
      bấm lần 2 khi đang chạy để hủy ngay lập tức và thả toàn bộ phím.
    - Pure Silent Aim (ReplicatedStorage.Mouse + LocalPlayer:GetMouse() __index + Tool.MousePos),
      KHÔNG xoay Camera.
    - Hỗ trợ Target Selection (Nearest / Closest To Crosshair / Máu thấp nhất, Players Only / Players+NPC),
      Movement Prediction, FaceTargetOnCast, Target ESP, Auto Buso Haki (J) định kỳ,
      full sequence parsing + TOOL_ALIASES + CustomComboBuilder hooks.
]]

local AutoCombo = {}

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local Workspace = game:GetService("Workspace")

local CONFIG_PATH = "ZenHub/autocombo.json"
local COMBO_TIMEOUT = 25

local KEYCODE_MAP = {
    ["1"] = Enum.KeyCode.One,
    ["2"] = Enum.KeyCode.Two,
    ["3"] = Enum.KeyCode.Three,
    ["4"] = Enum.KeyCode.Four,
    ["5"] = Enum.KeyCode.Five,
    ["6"] = Enum.KeyCode.Six,
    ["7"] = Enum.KeyCode.Seven,
    ["8"] = Enum.KeyCode.Eight,
    ["9"] = Enum.KeyCode.Nine,
    Q = Enum.KeyCode.Q,
    E = Enum.KeyCode.E,
    R = Enum.KeyCode.R,
    T = Enum.KeyCode.T,
    F = Enum.KeyCode.F,
    J = Enum.KeyCode.J,
    Z = Enum.KeyCode.Z,
    X = Enum.KeyCode.X,
    C = Enum.KeyCode.C,
    V = Enum.KeyCode.V,
    G = Enum.KeyCode.G,
    SPACE = Enum.KeyCode.Space,
}

local SLOT_KEYS = {
    ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true,
    ["6"] = true, ["7"] = true, ["8"] = true, ["9"] = true,
}

local DEFAULT_CFG = {
    ConfigVersion = 34,
    TriggerKey = "F6",
    DetectionRange = 350,
    ComboRange = 200,
    TargetPriority = "Nearest",
    TargetMode = "Players Only",
    SavedCombo = "Không có",
    SequenceText = "",
    StepDelay = 0.04,
    SlotDelay = 0.12,
    FastComboMode = true,
    FaceTargetOnCast = true,
    AutoBusoHaki = true,
    IgnoreTeammates = true,
    RequirePvPCheck = true,
    CancelOnTargetLost = true,
    TargetESP = true,
    SilentAim = true,
    PredictMovement = true,
    PredictStrength = 1.0,
}

local isBloxFruits = ReplicatedStorage:FindFirstChild("AllianceUtil") ~= nil

local okGlobal, bfGlobalTable = pcall(function()
    local mod = ReplicatedStorage:FindFirstChild("Global")
    if mod and mod:IsA("ModuleScript") then
        return require(mod)
    end
    return nil
end)
if not okGlobal or type(bfGlobalTable) ~= "table" then
    bfGlobalTable = nil
end

local okMouseMod, bfMouseTable = pcall(function()
    local mod = ReplicatedStorage:FindFirstChild("Mouse")
    if mod and mod:IsA("ModuleScript") then
        return require(mod)
    end
    return nil
end)
if not okMouseMod or type(bfMouseTable) ~= "table" then
    bfMouseTable = nil
end

local function parseSequence(seqText)
    local steps = {}
    for token in string.gmatch(tostring(seqText or ""), "[^,]+") do
        local clean = string.gsub(token, "^%s*(.-)%s*$", "%1")
        if #clean > 0 then
            if SLOT_KEYS[clean] then
                table.insert(steps, {
                    Kind = "Slot",
                    Key = clean,
                    HoldDuration = 0,
                    Label = "Slot " .. clean,
                })
            else
                local parenKey, parenSec = string.match(clean, "^([A-Za-z])%((%d+%.?%d*)s?%)$")
                if parenKey and parenSec then
                    local k = string.upper(parenKey)
                    local sec = tonumber(parenSec) or 0
                    if KEYCODE_MAP[k] then
                        table.insert(steps, {
                            Kind = "Skill",
                            Key = k,
                            HoldDuration = math.clamp(sec, 0, 10),
                            Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                        })
                    end
                else
                    local holdKey, holdSecStr = string.match(clean, "^([A-Za-z]):(%d+%.?%d*)s?$")
                    if holdKey and holdSecStr then
                        local k = string.upper(holdKey)
                        local sec = tonumber(holdSecStr) or 0
                        if KEYCODE_MAP[k] then
                            table.insert(steps, {
                                Kind = "Skill",
                                Key = k,
                                HoldDuration = math.clamp(sec, 0, 10),
                                Label = sec > 0 and string.format("%s (Hold %.1fs)", k, sec) or k,
                            })
                        end
                    else
                        local tTypeHold, kHold, secHold = string.match(clean, "^([^:]+):([A-Za-z0-9]+):([%d%.]+)$")
                        if tTypeHold and kHold and secHold then
                            local k = string.upper(kHold)
                            local dur = math.clamp(tonumber(secHold) or 0, 0, 8)
                            if KEYCODE_MAP[k] then
                                table.insert(steps, {
                                    Kind = "Skill",
                                    ToolType = tTypeHold,
                                    Key = k,
                                    HoldDuration = dur,
                                    Label = string.format("%s:%s(%.1fs)", tTypeHold, k, dur),
                                })
                            end
                        else
                            local toolType, keyPart = string.match(clean, "^([^:]+):([A-Za-z0-9]+)$")
                            if toolType and keyPart then
                                local k = string.upper(keyPart)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        ToolType = toolType,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = toolType .. ":M1",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        ToolType = toolType,
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = toolType .. ":" .. k,
                                    })
                                end
                            else
                                local k = string.upper(clean)
                                if k == "M1" or k == "CLICK" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        IsClick = true,
                                        Key = "M1",
                                        HoldDuration = 0,
                                        Label = "M1",
                                    })
                                elseif k == "SORU" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "R",
                                        HoldDuration = 0,
                                        Label = "SORU",
                                    })
                                elseif k == "V3" or k == "RACE" then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        NoToolRequired = true,
                                        Key = "T",
                                        HoldDuration = 0,
                                        Label = "V3",
                                    })
                                elseif KEYCODE_MAP[k] then
                                    table.insert(steps, {
                                        Kind = "Skill",
                                        Key = k,
                                        HoldDuration = 0,
                                        Label = k,
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return steps
end

local function isValidCharacter(char)
    if typeof(char) ~= "Instance" or not char:IsA("Model") or not char.Parent then
        return false, nil, nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then
        return false, nil, nil
    end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp or not hrp:IsA("BasePart") then
        return false, nil, nil
    end
    return true, hum, hrp
end

local function isPlayerHostile(localPlr, targetPlr, ignoreTeammates)
    if not targetPlr or targetPlr == localPlr or targetPlr.Parent ~= Players then
        return false
    end
    if localPlr:GetAttribute("InSafeZone") == true or targetPlr:GetAttribute("InSafeZone") == true then
        return false
    end
    if localPlr:GetAttribute("PvPEnabled") == false or targetPlr:GetAttribute("PvPEnabled") == false then
        return false
    end
    local targetChar = targetPlr.Character
    if targetChar and (targetChar:FindFirstChild("PvPDisabled") or targetChar:GetAttribute("SafeZone") == true) then
        return false
    end

    if ignoreTeammates then
        local t1 = localPlr.Team and localPlr.Team.Name or nil
        local t2 = targetPlr.Team and targetPlr.Team.Name or nil
        local inBloxFruits = isBloxFruits or (t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines")
        if inBloxFruits then
            local okAlly, isAlly = pcall(function()
                return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
            end)
            if okAlly and isAlly then
                return false
            end
            if t1 == "Marines" and t2 == "Marines" then
                return false
            end
        else
            if not localPlr.Neutral and not targetPlr.Neutral and localPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
                return false
            end
            local f1 = localPlr:GetAttribute("Faction")
            local f2 = targetPlr:GetAttribute("Faction")
            if f1 ~= nil and f2 ~= nil and f1 == f2 then
                return false
            end
        end
    end
    return true
end

local function getEquippedTool(char)
    if not char then
        return nil
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

local function getHotbarItemName(localPlr, slotStr)
    local pg = localPlr:FindFirstChildOfClass("PlayerGui")
    local bpGui = pg and pg:FindFirstChild("Backpack")
    local hotbar = bpGui and bpGui:FindFirstChild("Hotbar")
    local container = hotbar and hotbar:FindFirstChild("Container")
    if not container then
        return nil
    end
    for _, slotObj in ipairs(container:GetChildren()) do
        if slotObj:IsA("GuiObject") then
            local h = slotObj:FindFirstChild("Hotkey") or slotObj:FindFirstChild("Number")
            if h and h:IsA("TextLabel") and h.Text == slotStr then
                local itemName = slotObj:GetAttribute("ItemName")
                if type(itemName) == "string" and #itemName > 0 then
                    return itemName
                end
            end
        end
    end
    return nil
end

local function pressKeyDown(key, heldKeys)
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    if heldKeys then
        heldKeys[key] = true
    end
    VirtualInputManager:SendKeyEvent(true, kc, false, game)
end

local function releaseKeyUp(key, heldKeys)
    if heldKeys then
        heldKeys[key] = nil
    end
    local kc = KEYCODE_MAP[key]
    if not kc then
        return
    end
    VirtualInputManager:SendKeyEvent(false, kc, false, game)
end

local function releaseAllHeldKeys(heldKeys)
    if not heldKeys then
        return
    end
    for k, isHeld in pairs(heldKeys) do
        if isHeld then
            pcall(releaseKeyUp, k, heldKeys)
        end
    end
    table.clear(heldKeys)
end

local function performLeftClick()
    local cam = Workspace.CurrentCamera
    local cx = cam and (cam.ViewportSize.X * 0.5) or 500
    local cy = cam and (cam.ViewportSize.Y * 0.5) or 300
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
    task.wait(0.02)
    VirtualInputManager:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
end

local function waitNotBusy(char, maxWaitSec, shouldAbortFn)
    if not char then
        return
    end
    local deadline = os.clock() + (maxWaitSec or 1.40)
    while os.clock() < deadline do
        if shouldAbortFn and shouldAbortFn() then
            return
        end
        local busyVal = char:FindFirstChild("Busy")
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        local isBusy = busyVal and busyVal:IsA("BoolValue") and busyVal.Value
        local isHolding = holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value
        local isGlobalBusy = bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil
        if not isBusy and not isHolding and not isGlobalBusy then
            return
        end
        RunService.Heartbeat:Wait()
    end
    if bfGlobalTable and bfGlobalTable.busy then
        local tool = getEquippedTool(char)
        local holdingVal = tool and tool:FindFirstChild("Holding")
        if not (holdingVal and holdingVal:IsA("BoolValue") and holdingVal.Value) then
            bfGlobalTable.busy = false
        end
    end
end

local function equipSlot(localPlr, char, hum, slotStr, slotDelay, heldKeys)
    if not char or not hum then
        return getEquippedTool(char)
    end
    local itemName = getHotbarItemName(localPlr, slotStr)
    local prevEquipped = getEquippedTool(char)
    if itemName and prevEquipped and prevEquipped.Name == itemName then
        return prevEquipped
    end

    local minEquipSec = math.max(0.11, tonumber(slotDelay) or 0.12)
    local equipStart = os.clock()
    pressKeyDown(slotStr, heldKeys)
    task.wait(0.055)
    releaseKeyUp(slotStr, heldKeys)

    local maxWait = math.max(0.24, minEquipSec)
    local deadline = equipStart + maxWait
    while os.clock() < deadline do
        local eq = getEquippedTool(char)
        local matched = false
        if eq then
            if itemName then
                matched = (eq.Name == itemName)
            else
                matched = (eq ~= prevEquipped)
            end
        end
        if matched then
            local rem = (equipStart + minEquipSec) - os.clock()
            if rem > 0 then
                task.wait(rem)
            end
            return eq
        end
        task.wait(0.02)
    end

    local eqAfterKey = getEquippedTool(char)
    if itemName and (not eqAfterKey or eqAfterKey.Name ~= itemName) then
        local bp = localPlr:FindFirstChildOfClass("Backpack")
        local tool = bp and bp:FindFirstChild(itemName)
        if tool and tool:IsA("Tool") then
            equipStart = os.clock()
            hum:EquipTool(tool)
            local retryEnd = equipStart + 0.10
            while os.clock() < retryEnd do
                if tool.Parent == char then
                    local rem = (equipStart + minEquipSec) - os.clock()
                    if rem > 0 then
                        task.wait(rem)
                    end
                    return tool
                end
                task.wait(0.02)
            end
        end
    end

    return getEquippedTool(char)
end

local cachedPingSec = 0.06
local lastPingReadAt = 0

local function getLivePingSec()
    local now = os.clock()
    if (now - lastPingReadAt) < 0.50 then
        return cachedPingSec
    end
    lastPingReadAt = now
    local ok, pingMs = pcall(function()
        return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(pingMs) == "number" and pingMs > 0 then
        cachedPingSec = math.clamp(pingMs / 1000, 0.03, 0.16)
    else
        cachedPingSec = 0.06
    end
    return cachedPingSec
end

local TOOL_FALLBACK_SLOT = {
    melee = "1",
    fruit = "2",
    sword = "3",
    gun = "4",
}

local function getExplicitToolCategory(t)
    if not t then
        return nil
    end
    local wType = string.lower(tostring(t:GetAttribute("WeaponType") or t:GetAttribute("Category") or t:GetAttribute("Type") or t.ToolTip or ""))
    if wType:find("blox fruit", 1, true) or wType == "fruit" or wType:find("devil fruit", 1, true) then
        return "fruit"
    end
    if wType:find("sword", 1, true) then
        return "sword"
    end
    if wType:find("gun", 1, true) then
        return "gun"
    end
    if wType:find("melee", 1, true) or wType:find("fighting", 1, true) or wType:find("combat", 1, true) then
        return "melee"
    end
    return nil
end

local function findToolByType(localPlr, char, desiredType)
    if not desiredType or not char then
        return getEquippedTool(char), true
    end
    local desiredLower = string.lower(desiredType)
    local current = getEquippedTool(char)
    local bp = localPlr:FindFirstChildOfClass("Backpack")

    -- 1. Đọc trực tiếp tên item tại đúng ô hotbar (1: Melee, 2: Fruit, 3: Sword, 4: Gun)
    local slotStr = TOOL_FALLBACK_SLOT[desiredLower]
    if slotStr then
        local hotbarName = getHotbarItemName(localPlr, slotStr)
        if hotbarName then
            if current and current.Name == hotbarName then
                return current, true
            end
            local hotbarTool = bp and bp:FindFirstChild(hotbarName)
            if hotbarTool and hotbarTool:IsA("Tool") then
                return hotbarTool, false
            end
        end
    end

    -- 2. Chỉ dùng nhãn phân loại chính thức của game (ToolTip / WeaponType), không đoán theo tên vũ khí/trái
    if current and getExplicitToolCategory(current) == desiredLower then
        return current, true
    end
    if bp then
        for _, tool in ipairs(bp:GetChildren()) do
            if tool:IsA("Tool") and getExplicitToolCategory(tool) == desiredLower then
                return tool, false
            end
        end
    end

    return nil, false
end

local function equipToolByType(localPlr, char, hum, desiredType, slotDelay, heldKeys)
    if not desiredType or not char or not hum then
        return getEquippedTool(char)
    end
    local desiredLower = string.lower(desiredType)
    local prevEquipped = getEquippedTool(char)
    local tool, alreadyEquipped = findToolByType(localPlr, char, desiredType)
    if tool and alreadyEquipped then
        return tool
    end

    local function clearStaleBusy()
        local eq = getEquippedTool(char)
        local hVal = eq and eq:FindFirstChild("Holding")
        local isHolding = hVal and hVal:IsA("BoolValue") and hVal.Value
        if not isHolding then
            if bfGlobalTable and bfGlobalTable.busy then
                bfGlobalTable.busy = false
            end
            local busyVal = char:FindFirstChild("Busy")
            if busyVal and busyVal:IsA("BoolValue") and busyVal.Value then
                busyVal.Value = false
            end
        end
    end

    local minEquipSec = math.max(0.16, tonumber(slotDelay) or 0.16)
    local function tryHumEquip(targetTool, timeoutSec)
        if not targetTool then
            return false
        end
        local equipStart = os.clock()
        local deadline = equipStart + (timeoutSec or 0.40)
        local lastTry = 0
        local triedUnequip = false
        while os.clock() < deadline do
            if targetTool.Parent == char then
                local settled = os.clock() - equipStart
                local rem = minEquipSec - settled
                if rem > 0 then
                    task.wait(rem)
                end
                return true
            end
            if not triedUnequip and (os.clock() - equipStart) >= 0.08 then
                triedUnequip = true
                pcall(function()
                    hum:UnequipTools()
                end)
            end
            if (os.clock() - lastTry) >= 0.04 then
                lastTry = os.clock()
                pcall(function()
                    hum:EquipTool(targetTool)
                end)
            end
            task.wait(0.02)
        end
        return targetTool.Parent == char
    end

    -- Ưu tiên 1: Bấm thẳng phím số slot chuẩn (1: Melee, 2: Fruit, 3: Sword, 4: Gun) — không phụ thuộc tên vũ khí/trái
    local slotKey = TOOL_FALLBACK_SLOT[desiredLower]
    if slotKey and heldKeys then
        clearStaleBusy()
        local slotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if slotTool and slotTool.Parent == char and (slotTool == tool or slotTool ~= prevEquipped) then
            return slotTool
        end
    end

    -- Ưu tiên 2: EquipTool trực tiếp nếu tìm thấy tool theo hotbar/ToolTip
    if tool and not alreadyEquipped then
        if tryHumEquip(tool, 0.40) then
            return tool
        end
    end

    -- Ưu tiên 3: Thử bấm lại phím số slot 1 lần nữa sau khi dọn Busy
    if slotKey and heldKeys then
        task.wait(0.05)
        clearStaleBusy()
        local retrySlotTool = equipSlot(localPlr, char, hum, slotKey, slotDelay, heldKeys)
        if retrySlotTool and retrySlotTool.Parent == char and (retrySlotTool == tool or retrySlotTool ~= prevEquipped) then
            return retrySlotTool
        end
    end

    local matchedEq, isMatch = findToolByType(localPlr, char, desiredType)
    if isMatch and matchedEq and matchedEq.Parent == char then
        return matchedEq
    end
    if tool and tool.Parent == char then
        return tool
    end
    return nil
end

local function isSkillOnCooldown(localPlr, tool, key)
    if not tool then
        return false
    end
    local playerGui = localPlr:FindFirstChildOfClass("PlayerGui")
    local mainGui = playerGui and playerGui:FindFirstChild("Main")
    local skillsGui = mainGui and mainGui:FindFirstChild("Skills")
    local toolFrame = skillsGui and skillsGui:FindFirstChild(tool.Name)
    local keyFrame = toolFrame and toolFrame:FindFirstChild(key)
    local cdFrame = keyFrame and keyFrame:FindFirstChild("Cooldown")
    if cdFrame and cdFrame:IsA("GuiObject") and cdFrame.Visible then
        return cdFrame.Size.X.Scale > 0.02
    end
    return false
end

local motionTracker = {
    Root = nil :: BasePart?,
    PrevVel = Vector3.zero,
    SmoothVel = Vector3.zero,
    Accel = Vector3.zero,
    LastTime = 0,
}

local function updateMotionTracker(targetRoot)
    local now = os.clock()
    local vel = targetRoot.AssemblyLinearVelocity
    if motionTracker.Root ~= targetRoot or (now - motionTracker.LastTime) > 0.25 then
        motionTracker.Root = targetRoot
        motionTracker.PrevVel = vel
        motionTracker.SmoothVel = vel
        motionTracker.Accel = Vector3.zero
        motionTracker.LastTime = now
        return vel, Vector3.zero
    end

    local dt = now - motionTracker.LastTime
    if dt < 0.012 then
        return motionTracker.SmoothVel, motionTracker.Accel
    end

    local alpha = math.clamp(dt * 16, 0.15, 0.70)
    local smoothVel = motionTracker.SmoothVel:Lerp(vel, alpha)
    local rawAccel = (smoothVel - motionTracker.PrevVel) / dt
    local horizAccel = Vector3.new(rawAccel.X, 0, rawAccel.Z)
    if horizAccel.Magnitude > 90 then
        horizAccel = horizAccel.Unit * 90
    end

    motionTracker.PrevVel = smoothVel
    motionTracker.SmoothVel = smoothVel
    motionTracker.Accel = horizAccel
    motionTracker.LastTime = now
    return smoothVel, horizAccel
end

local function getPredictedPos(targetRoot, predictMovement, localRoot, predictStrength, toolType)
    local pos = targetRoot.Position
    if not predictMovement then
        return pos
    end

    local rawVel = targetRoot.AssemblyLinearVelocity
    local vel, accel = updateMotionTracker(targetRoot)
    local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
    local rawHorizSpeed = Vector3.new(rawVel.X, 0, rawVel.Z).Magnitude
    -- Nếu địch bị hất văng/knockback quá mạnh hoặc đứng yên thì không phóng đại dự đoán
    if horizSpeed <= 1.2 or rawVel.Magnitude >= 220 or math.abs(rawVel.Y) > 75 then
        return pos
    end

    local isGun = (type(toolType) == "string" and string.lower(toolType) == "gun")
    local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 30
    local projSpeed = isGun and 420 or 260
    local travelTime = math.clamp(dist / projSpeed, 0, isGun and 0.11 or 0.18)
    local strength = math.clamp(tonumber(predictStrength) or 1.0, 0.3, 2.0)
    local leadTime = math.clamp((getLivePingSec() + 0.04 + travelTime) * strength, 0.04, isGun and 0.24 or 0.34)

    -- Khi vừa ăn đòn Sword/Fruit (tốc độ tức thời/knockback > 45), giảm mạnh leadTime và bỏ gia tốc
    local useAccel = accel
    if horizSpeed > 45 or rawHorizSpeed > 52 then
        leadTime = leadTime * 0.25
        useAccel = Vector3.zero
    end

    local horizLead = Vector3.new(vel.X, 0, vel.Z) * leadTime + useAccel * (0.22 * leadTime * leadTime)
    local maxLeadStuds = isGun and math.clamp(dist * 0.16, 1.5, 7.5) or math.clamp(dist * 0.22, 2.5, 10.5)
    if horizLead.Magnitude > maxLeadStuds then
        horizLead = horizLead.Unit * maxLeadStuds
    end

    local vertLead = math.clamp(vel.Y * (isGun and 0.025 or 0.04), -1.8, 1.8)
    return Vector3.new(pos.X + horizLead.X, pos.Y + vertLead, pos.Z + horizLead.Z)
end

function AutoCombo.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" then
        if tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
            for k, v in pairs(saved) do
                if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                    cfg[k] = v
                end
            end
        else
            for _, keepKey in ipairs({
                "TriggerKey", "DetectionRange", "ComboRange",
                "TargetPriority", "TargetMode", "SavedCombo", "SequenceText",
                "StepDelay", "SlotDelay", "FastComboMode", "FaceTargetOnCast",
                "IgnoreTeammates", "RequirePvPCheck", "CancelOnTargetLost",
                "TargetESP", "SilentAim", "PredictMovement", "PredictStrength",
            }) do
                if saved[keepKey] ~= nil and type(saved[keepKey]) == type(cfg[keepKey]) then
                    cfg[keepKey] = saved[keepKey]
                end
            end
        end
    end
    cfg.AutoBusoHaki = true

    local state = "SẴN SÀNG"
    local currentTarget = nil
    local currentDist = nil
    local currentSkill = "-"
    local stepIdx = 0
    local totalSteps = #parseSequence(cfg.SequenceText)
    local lastReason = "Sẵn sàng kích hoạt Macro"
    local comboRunning = false
    local activeComboTargetModel = nil
    local activeComboToolType = nil
    local cancelRequested = false
    local comboRunId = 0
    local activeComboThread = nil
    local uiDirty = true
    local heldKeys = {}

    local genv = type(getgenv) == "function" and getgenv() or {}
    if type(genv.__ZEN_AIM_STATE) == "table" then
        genv.__ZEN_AIM_STATE.Active = false
        genv.__ZEN_AIM_STATE.TargetPos = nil
    end

    genv.__ZEN_COMBO_RUNNING = false
    genv.__ZEN_SILENT_MOUSE = genv.__ZEN_SILENT_MOUSE or {
        Active = false,
        TargetPos = nil,
        TargetPart = nil,
        OriginPos = nil,
    }
    local silentMouse = genv.__ZEN_SILENT_MOUSE

    local function clearOwnedSilentMouse()
        if silentMouse.Owner == "AutoCombo" or not genv.__ZEN_AIMBOT_ACTIVE then
            silentMouse.Active = false
            silentMouse.TargetPos = nil
            silentMouse.TargetPart = nil
            silentMouse.OriginPos = nil
            silentMouse.Owner = nil
        end
    end

    local function buildAimCFrame(aimPos, originPos)
        if originPos then
            local dir = aimPos - originPos
            if dir.Magnitude > 0.05 then
                return CFrame.lookAt(aimPos, aimPos + dir.Unit)
            end
        end
        return CFrame.new(aimPos)
    end

    -- Pure Silent Aim: lazy-install hooks only when needed (prevents mobile startup crash & GC freeze)
    local isMobileClient = (Core.State and Core.State.Platform == "Mobile")
        or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
    local wrapClosure = (type(newcclosure) == "function") and newcclosure or function(fn)
        return fn
    end

    local localMouse = localPlr:GetMouse()
    genv.__ZEN_INDEX_HANDLER = function(self, key)
        if not silentMouse.Active or not silentMouse.TargetPos or not rawequal(self, localMouse) then
            return nil
        end
        if key == "Hit" then
            return buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
        elseif key == "Target" and silentMouse.TargetPart and silentMouse.TargetPart.Parent then
            return silentMouse.TargetPart
        elseif key == "Origin" and silentMouse.OriginPos then
            return buildAimCFrame(silentMouse.OriginPos, silentMouse.TargetPos)
        elseif key == "UnitRay" then
            local cam = Workspace.CurrentCamera
            local orig = (cam and cam.CFrame.Position) or silentMouse.OriginPos or Vector3.zero
            local dir = silentMouse.TargetPos - orig
            if dir.Magnitude > 0.05 then
                return Ray.new(orig, dir.Unit)
            end
        end
        return nil
    end

    if bfMouseTable and type(bfMouseTable) == "table" and genv.__ZEN_BF_MOUSE_PROXY then
        pcall(setmetatable, bfMouseTable, nil)
        genv.__ZEN_BF_MOUSE_PROXY = nil
    end

    local function ensureSilentMouseHooks()
        if bfMouseTable and not genv.__ZEN_MOUSE_HOOK_INSTALLED and type(filtergc) == "function" and type(hookfunction) == "function" then
            local okFallback, targetUpdateFn = pcall(filtergc, "function", { Name = "updateMouse" }, true)
            if okFallback and type(targetUpdateFn) == "function" then
                if type(isfunctionhooked) == "function" and isfunctionhooked(targetUpdateFn) and type(restorefunction) == "function" then
                    pcall(restorefunction, targetUpdateFn)
                end
                local origUpdateMouse
                local okHook = pcall(function()
                    origUpdateMouse = hookfunction(targetUpdateFn, wrapClosure(function(...)
                        origUpdateMouse(...)
                        if silentMouse.Active and silentMouse.TargetPos then
                            bfMouseTable.Hit = buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
                            if silentMouse.TargetPart and silentMouse.TargetPart.Parent then
                                bfMouseTable.Target = silentMouse.TargetPart
                            end
                        end
                    end))
                end)
                if okHook then
                    genv.__ZEN_MOUSE_HOOK_INSTALLED = true
                    genv.__ZEN_MOUSE_HOOK_FN = targetUpdateFn
                end
            end
        end

        -- Mobile executors (Delta/Arceus/Codex ARM64) frequently crash on game.__index hookmetamethod;
        -- RenderStep already updates bfMouseTable.Hit/Target every frame safely on Mobile.
        if not isMobileClient and not genv.__ZEN_MOUSE_METAHOOK_INSTALLED and type(hookmetamethod) == "function" and type(checkcaller) == "function" then
            local origIndex
            local okMeta = pcall(function()
                origIndex = hookmetamethod(game, "__index", wrapClosure(function(self, key)
                    if silentMouse.Active and not checkcaller() and genv.__ZEN_INDEX_HANDLER then
                        local override = genv.__ZEN_INDEX_HANDLER(self, key)
                        if override ~= nil then
                            return override
                        end
                    end
                    return origIndex(self, key)
                end))
            end)
            if okMeta then
                genv.__ZEN_MOUSE_METAHOOK_INSTALLED = true
            end
        end
    end
    genv.__ZEN_ENSURE_SILENT_HOOKS = ensureSilentMouseHooks

    pcall(function()
        RunService:UnbindFromRenderStep("ZEN_SilentAimPost")
    end)
    RunService:BindToRenderStep("ZEN_SilentAimPost", Enum.RenderPriority.Last.Value + 5, function()
        if Core.State.Disposed or not silentMouse.Active or not silentMouse.TargetPos or not bfMouseTable then
            return
        end
        bfMouseTable.Hit = buildAimCFrame(silentMouse.TargetPos, silentMouse.OriginPos)
        if silentMouse.TargetPart and silentMouse.TargetPart.Parent then
            bfMouseTable.Target = silentMouse.TargetPart
        end
    end)

    -- Target ESP
    local espHighlight = nil
    local espBillboard = nil
    local espNameLabel = nil
    local espTargetModel = nil
    local tracerLine = nil
    local predictCircle = nil
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local okLine, lineObj = pcall(Drawing.new, "Line")
        if okLine and lineObj then
            lineObj.Color = Color3.fromRGB(0, 229, 255)
            lineObj.Thickness = 1.6
            lineObj.Transparency = 0.85
            lineObj.Visible = false
            tracerLine = lineObj
        end
        local okCircle, circleObj = pcall(Drawing.new, "Circle")
        if okCircle and circleObj then
            circleObj.Color = Color3.fromRGB(157, 78, 221)
            circleObj.Radius = 6
            circleObj.Thickness = 2
            circleObj.Filled = false
            circleObj.Transparency = 0.9
            circleObj.Visible = false
            predictCircle = circleObj
        end
    end

    local function clearESP()
        if espHighlight then
            pcall(function() espHighlight:Destroy() end)
            espHighlight = nil
        end
        if espBillboard then
            pcall(function() espBillboard:Destroy() end)
            espBillboard = nil
            espNameLabel = nil
        end
        espTargetModel = nil
        if tracerLine then
            pcall(function() tracerLine.Visible = false end)
        end
        if predictCircle then
            pcall(function() predictCircle.Visible = false end)
        end
    end

    local function ensureESPForTarget(targetModel, targetName, dist, hp, maxHp, inComboRange)
        if not cfg.TargetESP or not targetModel or not targetModel.Parent then
            clearESP()
            return
        end
        local root = targetModel:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") then
            clearESP()
            return
        end

        if espTargetModel ~= targetModel then
            clearESP()
            espTargetModel = targetModel

            local hl = Instance.new("Highlight")
            hl.Name = "ZEN_TargetESP"
            hl.FillColor = Color3.fromRGB(0, 229, 255)
            hl.OutlineColor = Color3.fromRGB(157, 78, 221)
            hl.FillTransparency = 0.65
            hl.OutlineTransparency = 0.1
            hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            hl.Adornee = targetModel
            hl.Parent = targetModel
            espHighlight = hl

            local bb = Instance.new("BillboardGui")
            bb.Name = "ZEN_TargetBillboard"
            bb.Size = UDim2.fromOffset(220, 44)
            bb.StudsOffset = Vector3.new(0, 4.2, 0)
            bb.AlwaysOnTop = true
            bb.Adornee = root
            bb.Parent = targetModel
            espBillboard = bb

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 13
            lbl.TextStrokeTransparency = 0.2
            lbl.TextColor3 = Color3.fromRGB(0, 229, 255)
            lbl.Parent = bb
            espNameLabel = lbl
        end

        if espHighlight then
            espHighlight.FillColor = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
        end
        if espNameLabel then
            espNameLabel.TextColor3 = inComboRange and Color3.fromRGB(46, 229, 157) or Color3.fromRGB(0, 229, 255)
            espNameLabel.Text = string.format("%s\n[%.1f studs | HP %d/%d]", tostring(targetName), dist or 0, math.floor(hp or 0), math.max(1, math.floor(maxHp or 1)))
        end
    end

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI COMBO", "")
    local targetCard = Components.Paragraph(tab, Core, "THÔNG TIN MỤC TIÊU", "")
    local sequenceInput = nil
    local savedComboMap = {}
    local savedComboMetaMap = {}
    local lastSyncedSeqText = nil

    local function loadSavedCombosFromBuilder()
        local options = { "Không có" }
        local map = {}
        local metaMap = {}
        local okRead, builderData = Core.SafeReadJson("ZenHub/customcombo_builder_v3.json", nil)
        if okRead and type(builderData) == "table" and type(builderData.Slots) == "table" then
            for idx, slot in ipairs(builderData.Slots) do
                if type(slot) == "table" and type(slot.Blocks) == "table" then
                    local tokens = {}
                    local stepMetas = {}
                    local stepDelays = {}
                    local extra = type(slot.ExtraActions) == "table" and slot.ExtraActions or {}
                    local slotSoruOn = extra.SoruAim == true
                    local slotV3On = extra.RaceV3 == true
                    local slotM1On = extra.BlockM1 == true

                    for bIdx, blk in ipairs(slot.Blocks) do
                        if type(blk) == "table" and blk.Enabled ~= false then
                            local w = tostring(blk.Weapon or "Melee")
                            local s = tostring(blk.Skill or "Z")
                            local tok
                            if w == "SORU" or w == "V3" then
                                tok = w
                            elseif blk.Mode == "HOLD" and s ~= "M1" then
                                tok = string.format("%s:%s:%.1f", w, s, math.max(0.1, tonumber(blk.Hold) or 0.5))
                            else
                                tok = string.format("%s:%s", w, s)
                            end
                            local dVal = tonumber(blk.Delay) or 0.08
                            table.insert(tokens, tok)
                            table.insert(stepDelays, dVal)
                            table.insert(stepMetas, {
                                Type = "SkillBlock",
                                BlockIndex = bIdx,
                                Weapon = w,
                                Skill = s,
                                Mode = blk.Mode,
                                Hold = blk.Hold,
                                Jumps = tonumber(blk.Jumps) or 0,
                                Backup = blk.Backup or "Không Có",
                                Delay = dVal,
                                soruAim = slotSoruOn and ((blk.soruAim == true) or (blk.SoruAim == true)),
                                raceV3 = slotV3On and ((blk.raceV3 == true) or (blk.RaceV3 == true)),
                                m1 = slotM1On and ((blk.m1 == true) or (blk.M1 == true)),
                            })
                        end
                    end

                    if #tokens > 0 then
                        local label = string.format("Slot %d: %s", idx, tostring(slot.Name or ("Combo " .. idx)))
                        table.insert(options, label)
                        map[label] = table.concat(tokens, ", ")
                        metaMap[label] = {
                            ExtraActions = {
                                SoruAim = slotSoruOn,
                                RaceV3 = slotV3On,
                                BlockM1 = slotM1On,
                            },
                            Steps = stepMetas,
                            Delays = stepDelays,
                        }
                    end
                end
            end
        end
        savedComboMap = map
        savedComboMetaMap = metaMap
        return options
    end

    local function getActiveSequenceText()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMap[cfg.SavedCombo]) == "string" and #savedComboMap[cfg.SavedCombo] > 0 then
            return savedComboMap[cfg.SavedCombo]
        end
        return tostring(cfg.SequenceText or "")
    end

    local function getActiveBlockMeta()
        if cfg.SavedCombo and cfg.SavedCombo ~= "Không có" and type(savedComboMetaMap[cfg.SavedCombo]) == "table" then
            return savedComboMetaMap[cfg.SavedCombo]
        end
        return type(genv.__ZEN_CUSTOM_BLOCK_META) == "table" and genv.__ZEN_CUSTOM_BLOCK_META or nil
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    genv.__ZEN_APPLY_CUSTOM_COMBO = function(seqText, perStepDelays, blockMeta)
        if type(seqText) == "string" then
            lastSyncedSeqText = seqText
            cfg.SequenceText = seqText
            totalSteps = #parseSequence(getActiveSequenceText())
            genv.__ZEN_CUSTOM_STEP_DELAYS = perStepDelays
            genv.__ZEN_CUSTOM_BLOCK_META = blockMeta
            if sequenceInput and type(sequenceInput.Set) == "function" then
                pcall(function()
                    sequenceInput:Set(seqText, true)
                end)
            end
            saveCfg()
            uiDirty = true
        end
    end

    local function isPointInPart(part, pos)
        if not part or not part:IsA("BasePart") then
            return false
        end
        if part.Shape == Enum.PartType.Ball then
            local r = math.max(part.Size.X, part.Size.Y, part.Size.Z) * 0.5
            return (part.Position - pos).Magnitude <= r
        end
        local rel = part.CFrame:PointToObjectSpace(pos)
        local half = part.Size * 0.5
        return math.abs(rel.X) <= half.X
            and math.abs(rel.Y) <= (half.Y + 12)
            and math.abs(rel.Z) <= half.Z
    end

    local function isInSafeZone(char, root)
        if not char or not root then
            return false
        end
        if char:FindFirstChildOfClass("ForceField") ~= nil then
            return true
        end
        if char:GetAttribute("SafeZone") == true or char:GetAttribute("InSafeZone") == true then
            return true
        end
        local szVal = char:FindFirstChild("SafeZone") or char:FindFirstChild("InSafeZone")
        if szVal and szVal:IsA("BoolValue") and szVal.Value then
            return true
        end
        local wo = Workspace:FindFirstChild("_WorldOrigin")
        local szFolder = (wo and wo:FindFirstChild("SafeZones")) or Workspace:FindFirstChild("SafeZones")
        if szFolder then
            for _, part in ipairs(szFolder:GetChildren()) do
                if isPointInPart(part, root.Position) then
                    return true
                end
            end
        end
        return false
    end

    local function isPvpReady(plr, char, root, isLocal)
        if not plr or not char then
            return false
        end
        if not root then
            root = char:FindFirstChild("HumanoidRootPart")
        end
        if isInSafeZone(char, root) then
            return false
        end
        if plr:GetAttribute("PvpDisabled") == true or plr:GetAttribute("PVPDisabled") == true then
            return false
        end
        if plr:GetAttribute("PvP") == false or plr:GetAttribute("PvPEnabled") == false then
            return false
        end
        if plr:GetAttribute("SafeZone") == true or plr:GetAttribute("InSafeZone") == true then
            return false
        end
        local pvpOffVal = char:FindFirstChild("PvpDisabled")
        if pvpOffVal and pvpOffVal:IsA("BoolValue") and pvpOffVal.Value then
            return false
        end
        if isLocal then
            local pg = plr:FindFirstChildOfClass("PlayerGui")
            local mainGui = pg and pg:FindFirstChild("Main")
            if mainGui then
                local pvpBtn = mainGui:FindFirstChild("PvpDisabled", true)
                if pvpBtn and pvpBtn:IsA("GuiObject") and pvpBtn.Visible then
                    return false
                end
            end
        end
        return true
    end

    local function findBestTarget(maxRange)
        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            return nil, nil
        end

        local rangeLimit = tonumber(maxRange) or cfg.DetectionRange
        local useCrosshair = (cfg.TargetPriority == "Closest To Crosshair")
        local useLowestHp = (cfg.TargetPriority == "Máu thấp nhất")
        local cam = useCrosshair and Workspace.CurrentCamera or nil
        local mousePos2D = useCrosshair and UserInputService:GetMouseLocation() or nil

        local bestScore = math.huge
        local bestHealth = math.huge
        local bestDist = nil
        local bestModel = nil
        local bestPlayer = nil
        local bestName = nil
        local bestHum = nil
        local bestRoot = nil
        local bestTeam = "Neutral"

        local function evaluateCandidate(model, plrObj, displayName, hum, root, teamName)
            local dist = (localRoot.Position - root.Position).Magnitude
            if dist > rangeLimit then
                return
            end

            local isBetter = false
            if useLowestHp then
                local hp = hum.Health
                if (hp < bestHealth - 0.01) or (math.abs(hp - bestHealth) <= 0.01 and (not bestDist or dist < bestDist)) then
                    isBetter = true
                end
            else
                local score = dist
                if useCrosshair and cam and mousePos2D then
                    local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                    if onScreen and vp.Z > 0 then
                        score = (Vector2.new(vp.X, vp.Y) - mousePos2D).Magnitude
                    else
                        score = 100000 + dist
                    end
                end
                if score < bestScore then
                    bestScore = score
                    isBetter = true
                end
            end

            if isBetter then
                bestHealth = hum.Health
                bestDist = dist
                bestModel = model
                bestPlayer = plrObj
                bestName = displayName
                bestHum = hum
                bestRoot = root
                bestTeam = teamName
            end
        end

        for _, candidate in ipairs(Players:GetPlayers()) do
            if isPlayerHostile(localPlr, candidate, cfg.IgnoreTeammates) then
                local alive, hum, root = isValidCharacter(candidate.Character)
                if alive and hum and root then
                    if not cfg.RequirePvPCheck or isPvpReady(candidate, candidate.Character, root, false) then
                        evaluateCandidate(
                            candidate.Character,
                            candidate,
                            candidate.DisplayName .. " (@" .. candidate.Name .. ")",
                            hum,
                            root,
                            candidate.Team and candidate.Team.Name or "Neutral"
                        )
                    end
                end
            end
        end

        if cfg.TargetMode == "Players + Enemies (NPC)" then
            local enemiesFolder = Workspace:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, npc in ipairs(enemiesFolder:GetChildren()) do
                    local alive, hum, root = isValidCharacter(npc)
                    if alive and hum and root then
                        evaluateCandidate(npc, nil, "[NPC] " .. npc.Name, hum, root, "Enemy NPC")
                    end
                end
            end
        end

        if not bestModel then
            return nil, nil
        end
        return {
            Model = bestModel,
            Player = bestPlayer,
            Name = bestName,
            Humanoid = bestHum,
            Root = bestRoot,
            Team = bestTeam,
        }, bestDist
    end

    local function updateSilentAim(tool, targetRoot, faceTarget, maxAimDist, toolType)
        if not targetRoot or not targetRoot.Parent then
            return
        end
        local char = localPlr.Character
        local lRoot = char and char:FindFirstChild("HumanoidRootPart")
        local effectiveType = toolType or activeComboToolType or (tool and getToolCategory(tool))
        local aimPos = getPredictedPos(targetRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength, effectiveType)
        local originPos = lRoot and lRoot.Position or nil
        if maxAimDist and originPos then
            local delta = aimPos - originPos
            if delta.Magnitude > maxAimDist then
                aimPos = originPos + delta.Unit * maxAimDist
            end
        end

        if cfg.SilentAim then
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = aimPos
            silentMouse.TargetPart = targetRoot
            silentMouse.OriginPos = originPos

            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(aimPos, originPos)
                bfMouseTable.Target = targetRoot
            end
        end

        local mousePosVal = tool and tool:FindFirstChild("MousePos")
        if mousePosVal and mousePosVal:IsA("Vector3Value") then
            mousePosVal.Value = aimPos
        end

        -- Chỉ xoay HumanoidRootPart phẳng ngang lúc tung chiêu (KHÔNG xoay Camera)
        if faceTarget and cfg.FaceTargetOnCast then
            if lRoot and lRoot:IsA("BasePart") then
                local flatTarget = Vector3.new(aimPos.X, lRoot.Position.Y, aimPos.Z)
                if (flatTarget - lRoot.Position).Magnitude > 0.3 then
                    lRoot.CFrame = CFrame.lookAt(lRoot.Position, flatTarget)
                end
            end
        end
    end

    local function getPriorityLabel()
        if cfg.TargetPriority == "Closest To Crosshair" then
            return "Gần tâm chuột"
        elseif cfg.TargetPriority == "Máu thấp nhất" then
            return "Máu thấp nhất"
        end
        return "Gần nhất"
    end

    local function refreshUI()
        local activeSeq = getActiveSequenceText()
        totalSteps = #parseSequence(activeSeq)
        Components.UpdateParagraph(statusCard, Core, string.format("TRẠNG THÁI: %s  |  MACRO (%s)", state, tostring(cfg.TriggerKey)), string.format(
            "Bước hiện tại: %s  (%d / %d)\nChuỗi chiêu: %s\nTình trạng: %s",
            currentSkill,
            stepIdx,
            totalSteps,
            #activeSeq > 0 and activeSeq or "(Trống)",
            lastReason
        ))

        local priorityLabel = getPriorityLabel()
        if currentTarget and currentDist then
            local hp = currentTarget.Humanoid and math.floor(currentTarget.Humanoid.Health) or 0
            local maxHp = currentTarget.Humanoid and math.max(1, math.floor(currentTarget.Humanoid.MaxHealth)) or 1
            local inCombo = currentDist <= cfg.ComboRange
            local inRange = inCombo and "TRONG TẦM COMBO" or "NGOÀI TẦM COMBO"
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: " .. tostring(currentTarget.Name), string.format(
                "Khoảng cách: %.1f studs (%s)\nƯu tiên: %s  |  Phe: %s  |  Máu: %d / %d",
                currentDist,
                inRange,
                priorityLabel,
                tostring(currentTarget.Team),
                hp,
                maxHp
            ))
            ensureESPForTarget(currentTarget.Model, currentTarget.Name, currentDist, hp, maxHp, inCombo)
        else
            Components.UpdateParagraph(targetCard, Core, "Mục tiêu: Không có", string.format(
                "Ưu tiên: %s  |  Quét: %d studs  |  Tầm combo: %d studs",
                priorityLabel,
                cfg.DetectionRange,
                cfg.ComboRange
            ))
            clearESP()
        end
    end

    local function stopCombo(reason)
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        activeComboTargetModel = nil
        activeComboToolType = nil
        genv.__ZEN_COMBO_RUNNING = false
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        currentSkill = "-"
        stepIdx = 0
        lastReason = reason or "Đã dừng"
        state = "SẴN SÀNG"
        uiDirty = true
        refreshUI()
    end

    local function ensureBusoHaki()
        if Core.State.Disposed or not cfg.AutoBusoHaki then
            return
        end
        if UserInputService:GetFocusedTextBox() then
            return
        end
        local alive, _, _ = isValidCharacter(localPlr.Character)
        if not alive then
            return
        end
        local char = localPlr.Character
        local hasBuso = char:FindFirstChild("HasBuso") ~= nil
            or char:GetAttribute("HasBuso") == true
            or char:GetAttribute("Buso") == true
            or localPlr:GetAttribute("HasBuso") == true
        if hasBuso then
            return
        end
        local remotes = ReplicatedStorage:FindFirstChild("Remotes")
        local commE = remotes and remotes:FindFirstChild("CommE")
        if commE and commE:IsA("RemoteEvent") then
            pcall(function()
                commE:FireServer("Buso")
            end)
            return
        end
        local cam = Workspace.CurrentCamera
        local isMobileOnly = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or (cam and cam.ViewportSize.X <= 980))
        if isMobileOnly then
            return
        end
        pressKeyDown("J", heldKeys)
        task.wait(0.03)
        releaseKeyUp("J", heldKeys)
    end

    local function executeCombo(targetData, myRunId)
        pcall(ensureSilentMouseHooks)
        comboRunning = true
        activeComboTargetModel = targetData and targetData.Model or nil
        activeComboToolType = nil
        genv.__ZEN_COMBO_RUNNING = true
        cancelRequested = false
        state = "ĐANG CHẠY COMBO"
        local steps = parseSequence(getActiveSequenceText())
        totalSteps = #steps
        local startedAt = os.clock()
        local lastSlotKey = nil

        local function shouldAbort()
            return Core.State.Disposed or cancelRequested or (myRunId ~= comboRunId)
        end

        ensureBusoHaki()

        for i, step in ipairs(steps) do
            if shouldAbort() then
                break
            end
            if (os.clock() - startedAt) > COMBO_TIMEOUT then
                lastReason = "Hết thời gian chờ combo"
                break
            end

            local localAlive, localHum, localRoot = isValidCharacter(localPlr.Character)
            local targetAlive, _, targetRoot = isValidCharacter(targetData.Model)
            if not localAlive or not localHum or not localRoot then
                lastReason = "Nhân vật đã chết"
                break
            end
            if not targetAlive or not targetRoot then
                lastReason = "Mục tiêu đã chết hoặc mất dấu"
                break
            end

            local dist = (localRoot.Position - targetRoot.Position).Magnitude
            currentDist = dist
            if cfg.CancelOnTargetLost and dist > math.max(cfg.ComboRange + 120, 260) then
                lastReason = "Mục tiêu ra ngoài tầm combo"
                break
            end
            if cfg.RequirePvPCheck then
                if not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
                    lastReason = "Bạn đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
                if targetData.Player and not isPvpReady(targetData.Player, targetData.Model, targetRoot, false) then
                    lastReason = "Mục tiêu đang tắt PvP hoặc ở Vùng An Toàn"
                    break
                end
            end

            local char = localPlr.Character
            if not step.NoToolRequired then
                if cfg.FastComboMode then
                    waitNotBusy(char, 0.62, shouldAbort)
                else
                    local _, alreadyEq = findToolByType(localPlr, char, step.ToolType)
                    if not step.IsClick or not alreadyEq then
                        waitNotBusy(char, 0.90, shouldAbort)
                    end
                end
            end
            if shouldAbort() then
                break
            end

            currentSkill = step.Label
            stepIdx = i

            if step.Kind == "Slot" then
                lastSlotKey = step.Key
                lastReason = "Đang rút " .. step.Label
                if cfg.SilentAim then
                    updateSilentAim(getEquippedTool(char), targetRoot, false)
                end
                equipSlot(localPlr, char, localHum, step.Key, cfg.SlotDelay, heldKeys)
                refreshUI()
            else
                local tool = nil
                local activeStep = step
                local blockMetaTable = getActiveBlockMeta()
                local stepMeta = blockMetaTable and ((type(blockMetaTable.Steps) == "table" and blockMetaTable.Steps[i]) or blockMetaTable[i]) or nil

                local function tryResolveBackup()
                    if type(stepMeta) ~= "table" then
                        return nil, nil
                    end
                    local bType = stepMeta.BackupToolType
                    local bKeyRaw = stepMeta.BackupKey
                    if (type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0)
                        and type(stepMeta.Backup) == "string"
                        and #stepMeta.Backup > 0
                        and stepMeta.Backup ~= "Không Có"
                    then
                        local parsedType, parsedKey = string.match(stepMeta.Backup, "^([^:]+):([A-Za-z0-9]+)$")
                        if parsedType and parsedKey then
                            bType = parsedType
                            bKeyRaw = parsedKey
                        end
                    end
                    if type(bType) ~= "string" or #bType == 0 or type(bKeyRaw) ~= "string" or #bKeyRaw == 0 then
                        return nil, nil
                    end
                    local bKey = string.upper(bKeyRaw)
                    local bIsClick = (bKey == "M1" or bKey == "CLICK")
                    if not bIsClick and not KEYCODE_MAP[bKey] then
                        return nil, nil
                    end
                    local bCand = findToolByType(localPlr, char, bType)
                    if bCand and not bIsClick and isSkillOnCooldown(localPlr, bCand, bKey) then
                        return nil, nil
                    end
                    local bTool = equipToolByType(localPlr, char, localHum, bType, cfg.SlotDelay, heldKeys)
                    if bTool and bTool.Parent == char and (bIsClick or not isSkillOnCooldown(localPlr, bTool, bKey)) then
                        return bTool, {
                            Kind = "Skill",
                            ToolType = bType,
                            Key = bIsClick and "M1" or bKey,
                            IsClick = bIsClick,
                            HoldDuration = 0,
                            Label = bType .. ":" .. (bIsClick and "M1" or bKey),
                        }
                    end
                    return nil, nil
                end

                if not activeStep.NoToolRequired then
                    local usedBackup = false
                    local candidateTool = findToolByType(localPlr, char, activeStep.ToolType)
                    if candidateTool and not activeStep.IsClick and isSkillOnCooldown(localPlr, candidateTool, activeStep.Key) then
                        local bTool, bStep = tryResolveBackup()
                        if bTool and bStep then
                            tool = bTool
                            activeStep = bStep
                            usedBackup = true
                            currentSkill = activeStep.Label .. " (Dự phòng)"
                        else
                            lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                    end
                    if not usedBackup then
                        tool = equipToolByType(localPlr, char, localHum, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                        if (not tool or tool.Parent ~= char) and lastSlotKey then
                            tool = equipSlot(localPlr, char, localHum, lastSlotKey, cfg.SlotDelay, heldKeys)
                        end
                        if not tool or tool.Parent ~= char then
                            lastReason = activeStep.Label .. " chưa trang bị vũ khí (Bỏ qua)"
                            refreshUI()
                            continue
                        end
                        if not activeStep.IsClick and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            local bTool, bStep = tryResolveBackup()
                            if bTool and bStep then
                                tool = bTool
                                activeStep = bStep
                                currentSkill = activeStep.Label .. " (Dự phòng)"
                            else
                                lastReason = activeStep.Label .. " đang hồi chiêu (Bỏ qua)"
                                refreshUI()
                                continue
                            end
                        end
                    end
                end

                lastReason = "Đang tung " .. activeStep.Label

                if activeStep.IsClick and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and dist > 18 then
                    lastReason = activeStep.Label .. " quá xa (" .. string.format("%.0f", dist) .. "s -> Bỏ qua)"
                    refreshUI()
                    continue
                end

                activeComboToolType = activeStep.ToolType
                if cfg.SilentAim or cfg.FaceTargetOnCast then
                    local clampDist = (activeStep.Label == "SORU") and 95 or nil
                    updateSilentAim(tool or getEquippedTool(char), targetRoot, true, clampDist, activeStep.ToolType)
                end

                local effectiveHold = activeStep.HoldDuration or 0
                if effectiveHold <= 0 and activeStep.ToolType and string.lower(activeStep.ToolType) == "sword" and activeStep.Key == "X" then
                    effectiveHold = 0.18
                end

                if activeStep.IsClick then
                    performLeftClick()
                    task.wait((activeStep.ToolType and string.lower(activeStep.ToolType) == "sword") and 0.04 or 0.02)
                elseif effectiveHold > 0 then
                    pressKeyDown(activeStep.Key, heldKeys)
                    local holdEnd = os.clock() + effectiveHold
                    local lastUiTick = os.clock()
                    while os.clock() < holdEnd do
                        if shouldAbort() then
                            break
                        end
                        local lOk = isValidCharacter(localPlr.Character)
                        local tOk, _, tRoot = isValidCharacter(targetData.Model)
                        if not lOk or not tOk then
                            cancelRequested = true
                            lastReason = "Mục tiêu đã chết khi đang giữ chiêu"
                            break
                        end
                        if (cfg.SilentAim or cfg.FaceTargetOnCast) and tRoot then
                            updateSilentAim(getEquippedTool(localPlr.Character), tRoot, true)
                        end
                        local remaining = holdEnd - os.clock()
                        currentSkill = string.format("%s (%.1fs)", activeStep.Key, math.max(0, remaining))
                        if (os.clock() - lastUiTick) >= 0.20 then
                            lastUiTick = os.clock()
                            refreshUI()
                        end
                        task.wait(math.min(0.04, math.max(0.01, remaining)))
                    end
                    local tOkEnd, _, tRootEnd = isValidCharacter(targetData.Model)
                    if (cfg.SilentAim or cfg.FaceTargetOnCast) and tOkEnd and tRootEnd then
                        updateSilentAim(getEquippedTool(localPlr.Character), tRootEnd, true)
                    end
                    releaseKeyUp(activeStep.Key, heldKeys)
                else
                    local function tapSkillKey()
                        releaseKeyUp(activeStep.Key, heldKeys)
                        pressKeyDown(activeStep.Key, heldKeys)
                        task.wait(0.08)
                        releaseKeyUp(activeStep.Key, heldKeys)
                    end

                    local function isSkillStarted()
                        local busyV = char and char:FindFirstChild("Busy")
                        if busyV and busyV:IsA("BoolValue") and busyV.Value then
                            return true
                        end
                        if bfGlobalTable and bfGlobalTable.busy ~= false and bfGlobalTable.busy ~= nil then
                            return true
                        end
                        if tool and isSkillOnCooldown(localPlr, tool, activeStep.Key) then
                            return true
                        end
                        return false
                    end

                    tapSkillKey()

                    if not activeStep.NoToolRequired and tool then
                        local verifyEnd = os.clock() + 0.09
                        local started = isSkillStarted()
                        while not started and os.clock() < verifyEnd do
                            if shouldAbort() then
                                break
                            end
                            RunService.Heartbeat:Wait()
                            started = isSkillStarted()
                        end
                        if not started and not shouldAbort() then
                            local tOkRetry, _, tRootRetry = isValidCharacter(targetData.Model)
                            local lOkRetry, lHumRetry = isValidCharacter(localPlr.Character)
                            if tOkRetry and tRootRetry and lOkRetry and lHumRetry then
                                if tool.Parent ~= localPlr.Character then
                                    tool = equipToolByType(localPlr, localPlr.Character, lHumRetry, activeStep.ToolType, cfg.SlotDelay, heldKeys)
                                end
                                if (cfg.SilentAim or cfg.FaceTargetOnCast) then
                                    local clampDistR = (activeStep.Label == "SORU") and 95 or nil
                                    updateSilentAim(tool or getEquippedTool(localPlr.Character), tRootRetry, true, clampDistR)
                                end
                                tapSkillKey()
                            end
                        end
                    end
                end

                if not activeStep.NoToolRequired and not activeStep.IsClick then
                    waitNotBusy(char, cfg.FastComboMode and 0.55 or 0.85, shouldAbort)
                end
                refreshUI()

                if type(stepMeta) == "table" and tonumber(stepMeta.Jumps) and tonumber(stepMeta.Jumps) > 0 then
                    local jumpCount = math.clamp(math.floor(tonumber(stepMeta.Jumps) or 0), 0, 5)
                    waitNotBusy(char, 0.45, shouldAbort)
                    releaseKeyUp("SPACE", heldKeys)
                    task.wait()
                    for j = 1, jumpCount do
                        if shouldAbort() then
                            break
                        end
                        local lOkJ, lHumJ, lRootJ = isValidCharacter(localPlr.Character)
                        if not lOkJ or not lHumJ or not lRootJ then
                            break
                        end
                        local prevY = lRootJ.Position.Y
                        pressKeyDown("SPACE", heldKeys)
                        if lHumJ.FloorMaterial ~= Enum.Material.Air then
                            lHumJ.Jump = true
                        end
                        task.wait(0.07)
                        releaseKeyUp("SPACE", heldKeys)

                        local curVel = lRootJ.AssemblyLinearVelocity
                        local jumped = (curVel.Y > 12)
                            or (lRootJ.Position.Y > prevY + 1.0)
                            or (lHumJ:GetState() == Enum.HumanoidStateType.Jumping)
                        if not jumped then
                            pcall(function()
                                lHumJ:ChangeState(Enum.HumanoidStateType.Jumping)
                            end)
                            lHumJ.Jump = true
                            task.wait(0.02)
                            local afterVel = lRootJ.AssemblyLinearVelocity
                            if afterVel.Y < 15 then
                                local jp = (lHumJ.JumpPower and lHumJ.JumpPower > 0) and lHumJ.JumpPower or 52
                                lRootJ.AssemblyLinearVelocity = Vector3.new(afterVel.X, math.max(afterVel.Y, jp), afterVel.Z)
                            end
                        end

                        if j < jumpCount then
                            task.wait(0.22)
                        else
                            task.wait(0.10)
                        end
                    end
                end

                if type(stepMeta) == "table" and not shouldAbort() then
                    local slotExtra = blockMetaTable and type(blockMetaTable.ExtraActions) == "table" and blockMetaTable.ExtraActions or nil
                    local wantV3 = (stepMeta.raceV3 == true) and (not slotExtra or slotExtra.RaceV3 == true)
                    local wantSoru = (stepMeta.soruAim == true) and (not slotExtra or slotExtra.SoruAim == true)
                    local wantM1 = (stepMeta.m1 == true) and (not slotExtra or slotExtra.BlockM1 == true)

                    if wantV3 and not shouldAbort() then
                        local tAliveV3, _, tRootV3 = isValidCharacter(targetData.Model)
                        if tAliveV3 and tRootV3 then
                            pressKeyDown("T", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("T", heldKeys)
                            if wantSoru or wantM1 then
                                task.wait(0.03)
                            end
                        end
                    end

                    if wantSoru and not shouldAbort() then
                        local tAliveS, _, tRootS = isValidCharacter(targetData.Model)
                        if tAliveS and tRootS then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootS, true, 95)
                            end
                            pressKeyDown("R", heldKeys)
                            task.wait(0.04)
                            releaseKeyUp("R", heldKeys)
                            if wantM1 then
                                task.wait(0.05)
                            end
                        end
                    end

                    if wantM1 and not shouldAbort() then
                        local tAliveM1, _, tRootM1 = isValidCharacter(targetData.Model)
                        if tAliveM1 and tRootM1 then
                            if cfg.SilentAim or cfg.FaceTargetOnCast then
                                updateSilentAim(getEquippedTool(localPlr.Character), tRootM1, true)
                            end
                            performLeftClick()
                            task.wait(0.03)
                        end
                    end
                end

                local aliveAfter = isValidCharacter(targetData.Model)
                if not aliveAfter then
                    lastReason = "Đã hạ gục mục tiêu"
                    break
                end

                local customDelay = type(genv.__ZEN_CUSTOM_STEP_DELAYS) == "table" and tonumber(genv.__ZEN_CUSTOM_STEP_DELAYS[i]) or nil
                if customDelay then
                    task.wait(math.max(0.01, customDelay))
                elseif activeStep.NoToolRequired then
                    task.wait(0.02)
                else
                    task.wait(math.max(0.01, cfg.StepDelay))
                end
            end
        end

        releaseAllHeldKeys(heldKeys)
        clearOwnedSilentMouse()
        if myRunId == comboRunId then
            comboRunning = false
            activeComboTargetModel = nil
            activeComboToolType = nil
            genv.__ZEN_COMBO_RUNNING = false
            activeComboThread = nil
            cancelRequested = false
            currentSkill = "-"
            stepIdx = 0
            state = "SẴN SÀNG"
            if lastReason:find("Đang tung") or lastReason:find("Đang rút") then
                lastReason = "Hoàn thành combo"
            end
            uiDirty = true
            refreshUI()
        end
    end

    local lastToggleAt = 0
    local function toggleCombo(triggerSource)
        if Core.State.Disposed then
            return
        end
        local now = os.clock()
        if (now - lastToggleAt) < 0.15 then
            return
        end
        lastToggleAt = now
        if comboRunning then
            stopCombo("Đã dừng bằng phím Macro")
            return
        end

        local activeSeq = getActiveSequenceText()
        local parsed = parseSequence(activeSeq)
        if #parsed == 0 then
            lastReason = "Chuỗi chiêu trống"
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", "Chưa có chiêu nào! Hãy nhập Chuỗi chiêu tùy chỉnh hoặc Áp dụng từ Tạo Combo Riêng.", 2)
            return
        end

        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            lastReason = "Nhân vật đã chết"
            uiDirty = true
            refreshUI()
            return
        end

        if cfg.RequirePvPCheck and not isPvpReady(localPlr, localPlr.Character, localRoot, true) then
            lastReason = "Bạn chưa bật PvP hoặc đang trong Vùng An Toàn"
            state = "TẮT PVP / VÙNG AN TOÀN"
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", lastReason, 2)
            return
        end

        local tgt, dist = findBestTarget(cfg.ComboRange)
        if not tgt or not dist then
            lastReason = string.format("Không có mục tiêu trong %d studs", cfg.ComboRange)
            uiDirty = true
            refreshUI()
            Components.Notify(Library, Core, "Macro Combo", lastReason, 2)
            return
        end

        currentTarget = tgt
        currentDist = dist
        lastReason = "Đã kích hoạt (" .. tostring(triggerSource or "Macro") .. ")"
        comboRunId += 1
        local myRunId = comboRunId
        activeComboThread = task.spawn(function()
            local okExec, errExec = pcall(executeCombo, tgt, myRunId)
            if not okExec and myRunId == comboRunId then
                comboRunning = false
                genv.__ZEN_COMBO_RUNNING = false
                activeComboThread = nil
                clearOwnedSilentMouse()
                releaseAllHeldKeys(heldKeys)
                lastReason = "Lỗi combo: " .. tostring(errExec)
                state = "SẴN SÀNG"
                uiDirty = true
                refreshUI()
            end
        end)
    end

    genv.__ZEN_TRIGGER_COMBO = function()
        toggleCombo("MobileButton")
    end

    -- RenderStepped: CHỈ bật Silent Aim khi đang COMBO_RUNNING (manual trigger)
    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed then
            return
        end

        local tgt = currentTarget
        local tRoot = tgt and tgt.Root
        local validTgt = tRoot and tRoot.Parent and tgt.Humanoid and tgt.Humanoid.Health > 0

        if comboRunning and activeComboTargetModel and activeComboTargetModel.Parent then
            local cAlive, _, cRoot = isValidCharacter(activeComboTargetModel)
            if cAlive and cRoot then
                tRoot = cRoot
                validTgt = true
            end
        end

        local lRoot = localPlr.Character and localPlr.Character:FindFirstChild("HumanoidRootPart")
        local needPredict = validTgt and (comboRunning or (cfg.TargetESP and cfg.PredictMovement))
        local predictedAimPos = needPredict and getPredictedPos(tRoot, cfg.PredictMovement, lRoot, cfg.PredictStrength, comboRunning and activeComboToolType or nil) or nil

        if validTgt and cfg.SilentAim and comboRunning and predictedAimPos then
            local originPos = lRoot and lRoot.Position or nil
            silentMouse.Owner = "AutoCombo"
            silentMouse.Active = true
            silentMouse.TargetPos = predictedAimPos
            silentMouse.TargetPart = tRoot
            silentMouse.OriginPos = originPos
            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(predictedAimPos, originPos)
                bfMouseTable.Target = tRoot
            end
        elseif silentMouse.Owner == "AutoCombo" or (not comboRunning and not genv.__ZEN_AIMBOT_ACTIVE) then
            clearOwnedSilentMouse()
        end

        if tracerLine or predictCircle then
            if cfg.TargetESP and validTgt and tRoot then
                local cam = Workspace.CurrentCamera
                if cam then
                    local vpPos, onScreen = cam:WorldToViewportPoint(tRoot.Position)
                    if tracerLine then
                        if onScreen and vpPos.Z > 0 then
                            local vpSize = cam.ViewportSize
                            tracerLine.From = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.88)
                            tracerLine.To = Vector2.new(vpPos.X, vpPos.Y)
                            tracerLine.Color = (currentDist and currentDist <= cfg.ComboRange)
                                and Color3.fromRGB(46, 229, 157)
                                or Color3.fromRGB(0, 229, 255)
                            tracerLine.Visible = true
                        else
                            tracerLine.Visible = false
                        end
                    end
                    if predictCircle then
                        if cfg.PredictMovement and predictedAimPos then
                            local pVp, pOn = cam:WorldToViewportPoint(predictedAimPos)
                            if pOn and pVp.Z > 0 then
                                predictCircle.Position = Vector2.new(pVp.X, pVp.Y)
                                predictCircle.Visible = true
                            else
                                predictCircle.Visible = false
                            end
                        else
                            predictCircle.Visible = false
                        end
                    end
                else
                    if tracerLine then tracerLine.Visible = false end
                    if predictCircle then predictCircle.Visible = false end
                end
            else
                if tracerLine then tracerLine.Visible = false end
                if predictCircle then predictCircle.Visible = false end
            end
        end
    end)

    -- UI Controls
    Components.Section(tab, Core, "Macro Keybind")

    local triggerKeybind = Components.Keybind(tab, Core, "Phím Kích Hoạt Combo", "Bấm lần 1 để chạy combo, bấm lần 2 để hủy ngay (Mặc định: F6)", cfg.TriggerKey, function()
        toggleCombo("Phím Macro")
    end)
    if triggerKeybind and type(triggerKeybind.OnChanged) == "function" then
        triggerKeybind:OnChanged(function(newKey)
            cfg.TriggerKey = tostring(newKey or "F6")
            saveCfg()
            uiDirty = true
        end)
    end

    Components.Section(tab, Core, "Combo")

    local savedComboOptions = loadSavedCombosFromBuilder()
    if not savedComboMap[cfg.SavedCombo] then
        cfg.SavedCombo = "Không có"
    end
    Components.Dropdown(tab, Core, "Combo đã lưu", "Chọn 'Không có' để chạy Chuỗi chiêu tùy chỉnh, hoặc chọn combo đã lưu", savedComboOptions, cfg.SavedCombo, function(selected)
        cfg.SavedCombo = tostring(selected or "Không có")
        totalSteps = #parseSequence(getActiveSequenceText())
        saveCfg()
        uiDirty = true
    end)

    sequenceInput = Components.Input(tab, Core, "Chuỗi Chiêu Tùy Chỉnh", "Tự đồng bộ với Tạo Combo Riêng (VD: Gun:Z, Fruit:M1, SORU, Sword:X)", "Nhập chuỗi chiêu...", cfg.SequenceText, function(text)
        if type(text) == "string" then
            cfg.SequenceText = text
            totalSteps = #parseSequence(getActiveSequenceText())
            if text ~= lastSyncedSeqText then
                genv.__ZEN_CUSTOM_STEP_DELAYS = nil
                genv.__ZEN_CUSTOM_BLOCK_META = nil
            end
            saveCfg()
            uiDirty = true
        end
    end)

    Components.Slider(tab, Core, "Độ Trễ Giữa Chiêu (s)", "Thời gian chờ giữa mỗi kỹ năng", 0.01, 1.0, cfg.StepDelay, 0.01, function(v)
        cfg.StepDelay = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Trễ Đổi Vũ Khí (s)", "Thời gian chờ tối đa khi đổi vũ khí/slot", 0.04, 0.5, cfg.SlotDelay, 0.01, function(v)
        cfg.SlotDelay = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Combo Nhanh / Bỏ Chờ Busy", "Giảm tối đa thời gian chờ Busy để tung combo siêu nhanh", cfg.FastComboMode, function(v)
        cfg.FastComboMode = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Chọn Mục Tiêu & Phạm Vi")

    Components.Dropdown(tab, Core, "Ưu Tiên Mục Tiêu", "Ưu tiên mục tiêu gần nhất, gần tâm chuột hoặc máu thấp nhất", {
        "Nearest",
        "Closest To Crosshair",
        "Máu thấp nhất",
    }, cfg.TargetPriority, function(selected)
        cfg.TargetPriority = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Chế Độ Mục Tiêu", "Chỉ người chơi đối địch hoặc bao gồm Enemy NPC", {
        "Players Only",
        "Players + Enemies (NPC)",
    }, cfg.TargetMode, function(selected)
        cfg.TargetMode = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Phạm Vi Quét (studs)", "Phạm vi hiển thị thông tin & ESP mục tiêu", 20, 1000, cfg.DetectionRange, 5, function(v)
        cfg.DetectionRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Tầm Combo (studs)", "Khoảng cách tối đa cho phép khi kích hoạt combo", 5, 300, cfg.ComboRange, 5, function(v)
        cfg.ComboRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Bỏ Qua Đồng Đội / Ally", "Bỏ qua đồng đội (Hải Quân hoặc Ally trong Blox Fruits)", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Kiểm Tra PvP & Vùng An Toàn", "Không combo nếu bạn hoặc địch chưa bật PvP hoặc đang ở trong vùng an toàn", cfg.RequirePvPCheck, function(v)
        cfg.RequirePvPCheck = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hủy Khi Mất Mục Tiêu", "Hủy combo nếu mục tiêu chết, thoát hoặc ra ngoài phạm vi", cfg.CancelOnTargetLost, function(v)
        cfg.CancelOnTargetLost = v
        saveCfg()
    end)

    Components.Section(tab, Core, "Ngắm Ẩn, Dự Đoán & Hiển Thị")

    Components.Toggle(tab, Core, "Ngắm Ẩn (Không Xoay Camera)", "Chiêu tự bay đúng hướng địch, không xoay Camera", cfg.SilentAim, function(v)
        cfg.SilentAim = v
        if not v then
            clearOwnedSilentMouse()
        end
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Dự Đoán Hướng Địch", "Đoán hướng chạy/lướt & độ cong di chuyển của địch để đón đầu chiêu", cfg.PredictMovement, function(v)
        cfg.PredictMovement = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ Mạnh Dự Đoán", "Độ mạnh đón đầu hướng địch (1.0 = cân bằng, 1.4+ = bắt địch lướt nhanh)", 0.4, 2.0, cfg.PredictStrength, 0.1, function(v)
        cfg.PredictStrength = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Xoay Mặt Về Địch Khi Tung Chiêu", "Xoay hướng nhân vật về phía địch lúc tung chiêu (không xoay Camera)", cfg.FaceTargetOnCast, function(v)
        cfg.FaceTargetOnCast = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "ESP Mục Tiêu & Đường Kẻ", "Hiện Highlight, tên/máu và đường kẻ chỉ tới mục tiêu", cfg.TargetESP, function(v)
        cfg.TargetESP = v
        if not v then
            clearESP()
        end
        saveCfg()
        uiDirty = true
    end)

    -- Passive target-preview, periodic Auto Buso Haki (0.75s), & UI refresh loop
    Core.SpawnTask(function()
        local busoAccum = 0
        while not Core.State.Disposed do
            if not comboRunning then
                local tgt, dist = findBestTarget(cfg.DetectionRange)
                currentTarget = tgt
                currentDist = dist
                refreshUI()
            elseif uiDirty then
                uiDirty = false
                refreshUI()
            end
            busoAccum += 0.15
            if busoAccum >= 0.75 then
                busoAccum = 0
                ensureBusoHaki()
            end
            task.wait(0.15)
        end
    end)

    Core.OnCleanup(function()
        comboRunId += 1
        cancelRequested = true
        comboRunning = false
        activeComboTargetModel = nil
        activeComboToolType = nil
        genv.__ZEN_COMBO_RUNNING = false
        genv.__ZEN_TRIGGER_COMBO = nil
        genv.__ZEN_INDEX_HANDLER = nil
        if activeComboThread and coroutine.status(activeComboThread) ~= "dead" then
            pcall(task.cancel, activeComboThread)
        end
        activeComboThread = nil
        clearOwnedSilentMouse()
        pcall(function()
            RunService:UnbindFromRenderStep("ZEN_SilentAimPost")
        end)
        releaseAllHeldKeys(heldKeys)
        clearESP()
        if tracerLine then
            pcall(function() tracerLine:Remove() end)
            tracerLine = nil
        end
        if predictCircle then
            pcall(function() predictCircle:Remove() end)
            predictCircle = nil
        end
    end)

    refreshUI()
    Core.SetModuleStatus("AutoCombo", true, "Loaded v34 (Macro 1-Key Toggle)")
end

return AutoCombo
end)

-- ======================================================================
-- MODULE: Aimbot
-- ======================================================================
__define("Aimbot", function()
--[[
    ZEN HUB - Aimbot.lua
    Trách nhiệm: Aimbot chuyên dụng cho PvP Blox Fruits (Silent Aim + Face On Cast + Dự đoán chuyển động + FOV/Target Lock).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Aimbot = {}

local CONFIG_PATH = "ZenHub/aimbot_cfg.json"

local AIM_PART = "HumanoidRootPart"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    Enabled = true,
    AimMode = "Khóa liên tục", -- "Khóa liên tục" | "Khi dùng chiêu / Click"
    TargetPriority = "Gần nhất (360°)", -- "Gần nhất (360°)" | "Gần tâm chuột nhất"
    AimRange = 300,
    FOVRadius = 260,
    ShowFOV = false,
    SilentAim = true,
    FaceTargetOnCast = true,
    PredictMovement = true,
    PredictStrength = 1.0,
    IgnoreTeammates = true,
    TargetMode = "Chỉ người chơi",
    ShowTracer = true,
    ShowPredictDot = true,
}

local SKILL_KEYS = {
    [Enum.KeyCode.Z] = true,
    [Enum.KeyCode.X] = true,
    [Enum.KeyCode.C] = true,
    [Enum.KeyCode.V] = true,
    [Enum.KeyCode.F] = true,
    [Enum.KeyCode.R] = true,
}

local cachedPingSec = 0.06
local lastPingReadAt = 0

local function getLivePingSec()
    local now = os.clock()
    if (now - lastPingReadAt) < 0.50 then
        return cachedPingSec
    end
    lastPingReadAt = now
    local ok, pingMs = pcall(function()
        return StatsService.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and type(pingMs) == "number" and pingMs > 0 then
        cachedPingSec = math.clamp(pingMs / 1000, 0.03, 0.16)
    else
        cachedPingSec = 0.06
    end
    return cachedPingSec
end

local function isValidCharacter(model)
    if not model or not model.Parent then
        return false, nil, nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not hum or not root or not root:IsA("BasePart") then
        return false, nil, nil
    end
    if hum.Health <= 0 then
        return false, nil, nil
    end
    return true, hum, root
end

local function isTeammate(localPlr, targetPlr)
    if not localPlr or not targetPlr then
        return false
    end
    local okAlly, isAlly = pcall(function()
        return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
    end)
    if okAlly and isAlly then
        return true
    end
    local t1 = localPlr.Team and localPlr.Team.Name or nil
    local t2 = targetPlr.Team and targetPlr.Team.Name or nil
    if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
        return (t1 == "Marines" and t2 == "Marines")
    end
    if localPlr.Neutral or targetPlr.Neutral then
        return false
    end
    if localPlr.Team ~= nil and targetPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
        return true
    end
    if localPlr.TeamColor ~= nil and targetPlr.TeamColor ~= nil and localPlr.TeamColor == targetPlr.TeamColor then
        return true
    end
    return false
end

local function buildAimCFrame(aimPos, originPos)
    if originPos then
        local dir = aimPos - originPos
        if dir.Magnitude > 0.05 then
            return CFrame.lookAt(aimPos, aimPos + dir.Unit)
        end
    end
    return CFrame.new(aimPos)
end

local function getEquippedTool(char)
    if not char then
        return nil
    end
    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") then
            return child
        end
    end
    return nil
end

function Aimbot.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end
    if cfg.AimMode == "Always Lock" then
        cfg.AimMode = "Khóa liên tục"
    elseif cfg.AimMode == "On Skill / Click" then
        cfg.AimMode = "Khi dùng chiêu / Click"
    end
    if cfg.TargetPriority == "Closest To Crosshair" then
        cfg.TargetPriority = "Gần tâm chuột nhất"
    elseif cfg.TargetPriority == "Nearest Distance" or cfg.TargetPriority == "Khoảng cách gần nhất" then
        cfg.TargetPriority = "Gần nhất (360°)"
    end
    if cfg.TargetMode == "Players Only" then
        cfg.TargetMode = "Chỉ người chơi"
    elseif cfg.TargetMode == "Players + Enemies (NPC)" then
        cfg.TargetMode = "Người chơi + Quái (NPC)"
    end

    local genv = type(getgenv) == "function" and getgenv() or {}
    genv.__ZEN_SILENT_MOUSE = genv.__ZEN_SILENT_MOUSE or {
        Active = false,
        TargetPos = nil,
        TargetPart = nil,
        OriginPos = nil,
        Owner = nil,
    }
    local silentMouse = genv.__ZEN_SILENT_MOUSE

    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local okMouseMod, bfMouseTable = pcall(function()
        local mod = ReplicatedStorage:FindFirstChild("Mouse")
        if mod and mod:IsA("ModuleScript") then
            return require(mod)
        end
        return nil
    end)
    if not okMouseMod or type(bfMouseTable) ~= "table" then
        bfMouseTable = nil
    end

    local motion = {
        Part = nil :: BasePart?,
        PrevVel = Vector3.zero,
        SmoothVel = Vector3.zero,
        Accel = Vector3.zero,
        LastTime = 0,
    }

    local function getPredictedAimPos(targetPart, localRoot)
        local pos = targetPart.Position
        if not cfg.PredictMovement then
            return pos
        end

        local now = os.clock()
        local vel = targetPart.AssemblyLinearVelocity
        if motion.Part ~= targetPart or (now - motion.LastTime) > 0.25 then
            motion.Part = targetPart
            motion.PrevVel = vel
            motion.SmoothVel = vel
            motion.Accel = Vector3.zero
            motion.LastTime = now
        else
            local dt = math.max(0.004, now - motion.LastTime)
            local alpha = math.clamp(dt * 20, 0.18, 0.78)
            local smoothVel = motion.SmoothVel:Lerp(vel, alpha)
            local rawAccel = (smoothVel - motion.PrevVel) / dt
            local horizAccel = Vector3.new(rawAccel.X, 0, rawAccel.Z)
            if horizAccel.Magnitude > 140 then
                horizAccel = horizAccel.Unit * 140
            end
            motion.PrevVel = smoothVel
            motion.SmoothVel = smoothVel
            motion.Accel = horizAccel
            motion.LastTime = now
        end

        local horizSpeed = Vector3.new(motion.SmoothVel.X, 0, motion.SmoothVel.Z).Magnitude
        if horizSpeed <= 1 or motion.SmoothVel.Magnitude >= 280 then
            return pos
        end

        local dist = (localRoot and localRoot.Parent) and (localRoot.Position - pos).Magnitude or 40
        local travelTime = math.clamp(dist / 250, 0, 0.20)
        local strength = math.clamp(tonumber(cfg.PredictStrength) or 1.0, 0.3, 2.0)
        local leadTime = math.clamp((getLivePingSec() + 0.04 + travelTime) * strength, 0.04, 0.34)
        if horizSpeed > 65 then
            leadTime = leadTime * 0.35
        end

        local horizLead = Vector3.new(motion.SmoothVel.X, 0, motion.SmoothVel.Z) * leadTime
            + motion.Accel * (0.28 * leadTime * leadTime)
        local vertLead = math.clamp(motion.SmoothVel.Y * 0.045, -2.5, 2.5)
        return Vector3.new(pos.X + horizLead.X, pos.Y + vertLead, pos.Z + horizLead.Z)
    end

    local lockedTarget = nil
    local lockedDist = nil
    local lastCastAt = 0
    local uiDirty = true

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI AIMBOT", "")

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local function refreshUI()
        local tgtText = "Không có"
        if lockedTarget and lockedTarget.Root and lockedTarget.Root.Parent then
            local hp = lockedTarget.Humanoid and math.floor(lockedTarget.Humanoid.Health) or 0
            local spd = math.floor(lockedTarget.Root.AssemblyLinearVelocity.Magnitude)
            tgtText = string.format("%s (%.1f studs | Máu %d | Tốc độ %d)", tostring(lockedTarget.Name), lockedDist or 0, hp, spd)
        end
        Components.UpdateParagraph(statusCard, Core, string.format("AIMBOT: %s  |  %s", cfg.Enabled and "BẬT (F8)" or "TẮT (F8)", cfg.AimMode), string.format(
            "Mục tiêu đang khóa: %s\nƯu tiên: %s  |  Tầm ngắm: %d  |  FOV: %d",
            tgtText,
            cfg.TargetPriority,
            cfg.AimRange,
            cfg.FOVRadius
        ))
    end

    -- Drawing overlays
    local fovCircle, tracerLine, predictDot = nil, nil, nil
    if type(Drawing) == "table" and type(Drawing.new) == "function" then
        local okFov, c = pcall(Drawing.new, "Circle")
        if okFov and c then
            c.Color = Color3.fromRGB(0, 229, 255)
            c.Thickness = 1.5
            c.NumSides = 48
            c.Filled = false
            c.Transparency = 0.75
            c.Visible = false
            fovCircle = c
        end
        local okTr, l = pcall(Drawing.new, "Line")
        if okTr and l then
            l.Color = Color3.fromRGB(46, 229, 157)
            l.Thickness = 1.6
            l.Transparency = 0.85
            l.Visible = false
            tracerLine = l
        end
        local okDot, d = pcall(Drawing.new, "Circle")
        if okDot and d then
            d.Color = Color3.fromRGB(255, 80, 120)
            d.Radius = 5
            d.Thickness = 2
            d.Filled = true
            d.Transparency = 0.9
            d.Visible = false
            predictDot = d
        end
    end

    local pinHighlight = nil
    local pinHighlightModel = nil

    local function clearPinHighlight()
        if pinHighlight then
            pcall(function() pinHighlight:Destroy() end)
            pinHighlight = nil
        end
        pinHighlightModel = nil
    end

    local function updatePinHighlight(targetModel)
        if not cfg.Enabled or not cfg.ShowTracer or not targetModel or not targetModel.Parent then
            clearPinHighlight()
            return
        end
        if pinHighlight and pinHighlight.Parent and pinHighlightModel == targetModel then
            return
        end
        clearPinHighlight()
        local okHl, hl = pcall(function()
            local h = Instance.new("Highlight")
            h.Name = "ZEN_Aimbot_PinHighlight"
            h.Adornee = targetModel
            h.FillColor = Color3.fromRGB(46, 229, 157)
            h.OutlineColor = Color3.fromRGB(0, 229, 255)
            h.FillTransparency = 0.72
            h.OutlineTransparency = 0.10
            h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
            h.Parent = targetModel
            Core.TrackInstance(h)
            return h
        end)
        if okHl and hl then
            pinHighlight = hl
            pinHighlightModel = targetModel
        end
    end

    local function hideDrawings()
        if fovCircle then pcall(function() fovCircle.Visible = false end) end
        if tracerLine then pcall(function() tracerLine.Visible = false end) end
        if predictDot then pcall(function() predictDot.Visible = false end) end
        clearPinHighlight()
    end

    local function findBestTarget()
        local localAlive, _, localRoot = isValidCharacter(localPlr.Character)
        if not localAlive or not localRoot then
            return nil, nil
        end

        local cam = Workspace.CurrentCamera
        local mouseLoc = UserInputService:GetMouseLocation()
        local bestScore = math.huge
        local bestData, bestDist = nil, nil

        local function considerModel(model, name, teamName)
            local ok, hum, root = isValidCharacter(model)
            if not ok or not root then
                return
            end
            local aimPart = model:FindFirstChild(AIM_PART) or root
            if not aimPart or not aimPart:IsA("BasePart") then
                aimPart = root
            end
            local dist = (localRoot.Position - root.Position).Magnitude
            if dist > cfg.AimRange then
                return
            end

            local score = dist
            if (cfg.TargetPriority == "Gần tâm chuột nhất" or cfg.TargetPriority == "Closest To Crosshair") and cam then
                local vp, onScreen = cam:WorldToViewportPoint(aimPart.Position)
                if not onScreen or vp.Z <= 0 then
                    return
                end
                local screenDist = (Vector2.new(vp.X, vp.Y) - mouseLoc).Magnitude
                if screenDist > cfg.FOVRadius then
                    return
                end
                score = screenDist + dist * 0.08
            end

            if score < bestScore then
                bestScore = score
                bestDist = dist
                bestData = {
                    Model = model,
                    Name = name,
                    Humanoid = hum,
                    Root = root,
                    AimPart = aimPart,
                    Team = teamName,
                }
            end
        end

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= localPlr then
                if not (cfg.IgnoreTeammates and isTeammate(localPlr, plr)) then
                    considerModel(plr.Character, plr.Name, plr.Team and plr.Team.Name or "Neutral")
                end
            end
        end

        if cfg.TargetMode == "Người chơi + Quái (NPC)" or cfg.TargetMode == "Players + Enemies (NPC)" then
            local enemiesFolder = Workspace:FindFirstChild("Enemies")
            if enemiesFolder then
                for _, npc in ipairs(enemiesFolder:GetChildren()) do
                    if npc:IsA("Model") then
                        considerModel(npc, npc.Name, "EnemyNPC")
                    end
                end
            end
        end

        return bestData, bestDist
    end

    -- UI Controls
    local enableToggle = Components.Toggle(tab, Core, "Bật Aimbot (F8)", "Bật/tắt Aimbot khóa mục tiêu khi đánh tay hoặc PvP", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
            lockedTarget = nil
            lockedDist = nil
            hideDrawings()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Chế độ ngắm", "Khóa liên tục hoặc chỉ khóa ngay lúc bạn bấm chiêu / click", {
        "Khóa liên tục",
        "Khi dùng chiêu / Click",
    }, cfg.AimMode, function(selected)
        cfg.AimMode = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Dropdown(tab, Core, "Ưu tiên mục tiêu", "Gần nhất (360°): tự khóa mục tiêu gần nhất trong tầm (không cần FOV) | Gần tâm chuột: trong vòng FOV", {
        "Gần nhất (360°)",
        "Gần tâm chuột nhất",
    }, cfg.TargetPriority, function(selected)
        cfg.TargetPriority = selected
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Tầm ngắm tối đa (studs)", "Khoảng cách tối đa để Aimbot khóa mục tiêu", 30, 500, cfg.AimRange, 10, function(v)
        cfg.AimRange = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hiện vòng tròn FOV", "Hiện vòng tròn FOV quanh con trỏ chuột", cfg.ShowFOV, function(v)
        cfg.ShowFOV = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Bán kính FOV (px)", "Bán kính vòng tròn tìm mục tiêu quanh con trỏ chuột", 40, 600, cfg.FOVRadius, 10, function(v)
        cfg.FOVRadius = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Silent Aim (Khóa tọa độ)", "Bẻ tọa độ chiêu thẳng vào địch mà không giật camera", cfg.SilentAim, function(v)
        cfg.SilentAim = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Quay mặt về mục tiêu khi đánh", "Tự quay nhân vật về phía địch ngay khi bấm chiêu/M1", cfg.FaceTargetOnCast, function(v)
        cfg.FaceTargetOnCast = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Dự đoán chuyển động", "Đoán trước hướng chạy/lướt theo ping để chiêu không bay sau lưng", cfg.PredictMovement, function(v)
        cfg.PredictMovement = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ mạnh dự đoán", "Độ mạnh đón đầu hướng địch", 0.4, 2.0, cfg.PredictStrength, 0.1, function(v)
        cfg.PredictStrength = v
        saveCfg()
    end)

    Components.Dropdown(tab, Core, "Đối tượng mục tiêu", "Chỉ người chơi đối địch hoặc cả Enemy NPC", {
        "Chỉ người chơi",
        "Người chơi + Quái (NPC)",
    }, cfg.TargetMode, function(selected)
        cfg.TargetMode = selected
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Bỏ qua đồng đội / Đồng minh", "Không khóa mục tiêu đồng đội", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Hiện đường kẻ & ghim mục tiêu", "Hiện đường kẻ, chấm dự đoán và highlight ghim mục tiêu đang khóa", cfg.ShowTracer, function(v)
        cfg.ShowTracer = v
        cfg.ShowPredictDot = v
        if not v then
            clearPinHighlight()
        end
        saveCfg()
    end)

    -- Hotkey F8 & Cast-trigger listener
    Core.Connect(UserInputService.InputBegan, function(input)
        if Core.State.Disposed or UserInputService:GetFocusedTextBox() then
            return
        end
        if input.KeyCode == Enum.KeyCode.F8 then
            cfg.Enabled = not cfg.Enabled
            if enableToggle and type(enableToggle.Set) == "function" then
                pcall(function() enableToggle:Set(cfg.Enabled) end)
            end
            if not cfg.Enabled then
                genv.__ZEN_AIMBOT_ACTIVE = false
                if silentMouse.Owner == "Aimbot" then
                    silentMouse.Active = false
                    silentMouse.TargetPos = nil
                    silentMouse.TargetPart = nil
                    silentMouse.OriginPos = nil
                    silentMouse.Owner = nil
                end
                hideDrawings()
            end
            saveCfg()
            uiDirty = true
            return
        end

        if not cfg.Enabled then
            return
        end

        local isCastInput = SKILL_KEYS[input.KeyCode]
            or input.UserInputType == Enum.UserInputType.MouseButton1
        if isCastInput then
            lastCastAt = os.clock()
            if cfg.FaceTargetOnCast and lockedTarget and lockedTarget.AimPart and lockedTarget.AimPart.Parent then
                local char = localPlr.Character
                local lRoot = char and char:FindFirstChild("HumanoidRootPart")
                if lRoot and lRoot:IsA("BasePart") then
                    local aimPos = getPredictedAimPos(lockedTarget.AimPart, lRoot)
                    local flat = Vector3.new(aimPos.X, lRoot.Position.Y, aimPos.Z)
                    if (flat - lRoot.Position).Magnitude > 0.3 then
                        lRoot.CFrame = CFrame.lookAt(lRoot.Position, flat)
                    end
                end
            end
        end
    end)

    local lastSearchAt = 0
    local lastUiAt = 0

    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed then
            return
        end

        local cam = Workspace.CurrentCamera
        if fovCircle then
            if cfg.Enabled and cfg.ShowFOV and (cfg.TargetPriority == "Gần tâm chuột nhất" or cfg.TargetPriority == "Closest To Crosshair") then
                local mLoc = UserInputService:GetMouseLocation()
                fovCircle.Position = mLoc
                fovCircle.Radius = cfg.FOVRadius
                fovCircle.Visible = true
            else
                fovCircle.Visible = false
            end
        end

        if not cfg.Enabled then
            genv.__ZEN_AIMBOT_ACTIVE = false
            hideDrawings()
            return
        end

        local now = os.clock()
        if (now - lastSearchAt) >= 0.04 then
            lastSearchAt = now
            lockedTarget, lockedDist = findBestTarget()
            uiDirty = true
        end

        local validTgt = lockedTarget
            and lockedTarget.AimPart
            and lockedTarget.AimPart.Parent
            and lockedTarget.Humanoid
            and lockedTarget.Humanoid.Health > 0

        if not validTgt then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
            if tracerLine then tracerLine.Visible = false end
            if predictDot then predictDot.Visible = false end
            clearPinHighlight()
            if uiDirty and (now - lastUiAt) >= 0.20 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        updatePinHighlight(lockedTarget.Model)

        local char = localPlr.Character
        local lRoot = char and char:FindFirstChild("HumanoidRootPart")
        local aimPos = getPredictedAimPos(lockedTarget.AimPart, lRoot)
        local originPos = lRoot and lRoot.Position or nil

        local shouldLockNow = (cfg.AimMode == "Khóa liên tục" or cfg.AimMode == "Always Lock") or ((now - lastCastAt) <= 0.45)

        if shouldLockNow and cfg.SilentAim and not genv.__ZEN_COMBO_RUNNING then
            genv.__ZEN_AIMBOT_ACTIVE = true
            silentMouse.Owner = "Aimbot"
            silentMouse.Active = true
            silentMouse.TargetPos = aimPos
            silentMouse.TargetPart = lockedTarget.AimPart
            silentMouse.OriginPos = originPos
            if bfMouseTable then
                bfMouseTable.Hit = buildAimCFrame(aimPos, originPos)
                bfMouseTable.Target = lockedTarget.AimPart
            end
            local eqTool = getEquippedTool(char)
            local mPosVal = eqTool and eqTool:FindFirstChild("MousePos")
            if mPosVal and mPosVal:IsA("Vector3Value") then
                mPosVal.Value = aimPos
            end
        elseif not genv.__ZEN_COMBO_RUNNING then
            genv.__ZEN_AIMBOT_ACTIVE = false
            if silentMouse.Owner == "Aimbot" then
                silentMouse.Active = false
                silentMouse.TargetPos = nil
                silentMouse.TargetPart = nil
                silentMouse.OriginPos = nil
                silentMouse.Owner = nil
            end
        end

        if cam then
            if tracerLine and cfg.ShowTracer then
                local vp, onScreen = cam:WorldToViewportPoint(lockedTarget.AimPart.Position)
                if onScreen and vp.Z > 0 then
                    local vpSize = cam.ViewportSize
                    tracerLine.From = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.88)
                    tracerLine.To = Vector2.new(vp.X, vp.Y)
                    tracerLine.Visible = true
                else
                    tracerLine.Visible = false
                end
            elseif tracerLine then
                tracerLine.Visible = false
            end

            if predictDot and cfg.ShowPredictDot then
                local pVp, pOn = cam:WorldToViewportPoint(aimPos)
                if pOn and pVp.Z > 0 then
                    predictDot.Position = Vector2.new(pVp.X, pVp.Y)
                    predictDot.Visible = true
                else
                    predictDot.Visible = false
                end
            elseif predictDot then
                predictDot.Visible = false
            end
        end

        if uiDirty and (now - lastUiAt) >= 0.20 then
            uiDirty = false
            lastUiAt = now
            refreshUI()
        end
    end)

    Core.OnCleanup(function()
        genv.__ZEN_AIMBOT_ACTIVE = false
        if silentMouse.Owner == "Aimbot" then
            silentMouse.Active = false
            silentMouse.TargetPos = nil
            silentMouse.TargetPart = nil
            silentMouse.OriginPos = nil
            silentMouse.Owner = nil
        end
        if fovCircle then pcall(function() fovCircle:Remove() end) fovCircle = nil end
        if tracerLine then pcall(function() tracerLine:Remove() end) tracerLine = nil end
        if predictDot then pcall(function() predictDot:Remove() end) predictDot = nil end
        clearPinHighlight()
    end)

    refreshUI()
    Core.SetModuleStatus("Aimbot", true, "Đã tải v2 (360° Auto-Lock + Trace Ghim)")
end

return Aimbot
end)

-- ======================================================================
-- MODULE: CooldownHUD
-- ======================================================================
__define("CooldownHUD", function()
--[[
    ZEN HUB - CooldownHUD.lua
    Trách nhiệm: HUD nổi hiển thị trạng thái & thời gian hồi chiêu (Z/X/C/V/F) của toàn bộ vũ khí (Melee, Fruit, Sword, Gun).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CooldownHUD = {}

local CONFIG_PATH = "ZenHub/cooldownhud_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 1,
    Enabled = true,
    LockPosition = false,
    ShowReadyText = true,
    Opacity = 0.88,
    PosX = 24,
    PosY = 180,
}

local SKILL_KEYS = { "Z", "X", "C", "V", "F" }

local TOOL_CATEGORIES = {
    { Name = "Melee", Slot = 1, Keywords = { "melee", "fighting", "combat", "sanguine", "godhuman", "superhuman", "dragon talon", "sharkman", "electric claw", "death step", "dark step" } },
    { Name = "Trái", Slot = 2, Keywords = { "fruit", "blox fruit", "portal", "kitsune", "dough", "leopard", "buddha", "venom", "rumble", "ice", "light", "magma", "spirit", "control", "shadow", "trex", "mammoth" } },
    { Name = "Kiếm", Slot = 3, Keywords = { "sword", "katana", "cdk", "cursed dual", "ttk", "true triple", "yama", "tushita", "spikey", "cane", "trident", "anchor", "lamp", "buddy", "rengoku", "saber", "bisento", "pole" } },
    { Name = "Súng", Slot = 4, Keywords = { "gun", "guitar", "skull", "soul", "kabucha", "acidum", "bizarre", "serpent", "bow", "dragonstorm" } },
}

local function classifyTool(tool)
    local wType = string.lower(tostring(tool:GetAttribute("WeaponType") or tool.ToolTip or ""))
    local tName = string.lower(tool.Name)
    for _, cat in ipairs(TOOL_CATEGORIES) do
        for _, kw in ipairs(cat.Keywords) do
            if wType:find(kw, 1, true) or tName:find(kw, 1, true) then
                return cat.Name, cat.Slot
            end
        end
    end
    return nil, 99
end

local function getAllPlayerTools(localPlr)
    local list = {}
    local seen = {}
    local char = localPlr.Character
    if char then
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") and not seen[child] then
                seen[child] = true
                local cat, order = classifyTool(child)
                if cat then
                    table.insert(list, { Tool = child, Category = cat, Order = order, Equipped = true })
                end
            end
        end
    end
    local bp = localPlr:FindFirstChildOfClass("Backpack")
    if bp then
        for _, child in ipairs(bp:GetChildren()) do
            if child:IsA("Tool") and not seen[child] then
                seen[child] = true
                local cat, order = classifyTool(child)
                if cat then
                    table.insert(list, { Tool = child, Category = cat, Order = order, Equipped = false })
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.Order ~= b.Order then
            return a.Order < b.Order
        end
        return a.Tool.Name < b.Tool.Name
    end)
    return list
end

function CooldownHUD.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    -- Theo dõi tốc độ tụt thanh Cooldown để ước lượng số giây còn lại chính xác
    local cdTrackers = {} -- [toolName .. ":" .. key] = { LastScale, LastTime, EstRate, EstRem }

    local function readSkillCooldown(skillsGui, toolName, key)
        if not skillsGui then
            return false, 0, 0
        end
        local toolFrame = skillsGui:FindFirstChild(toolName)
        local keyFrame = toolFrame and toolFrame:FindFirstChild(key)
        if not keyFrame then
            return nil, 0, 0 -- skill không tồn tại trên vũ khí này
        end
        local cdFrame = keyFrame:FindFirstChild("Cooldown")
        if not cdFrame or not cdFrame:IsA("GuiObject") then
            return false, 0, 0
        end

        local scale = math.clamp(cdFrame.Size.X.Scale, 0, 1)
        local id = toolName .. ":" .. key
        local now = os.clock()
        local tr = cdTrackers[id]

        if scale <= 0.015 then
            cdTrackers[id] = nil
            return false, 0, 0
        end

        if not tr or scale > (tr.LastScale + 0.08) then
            cdTrackers[id] = {
                LastScale = scale,
                LastTime = now,
                EstRate = 0,
                EstRem = 0,
            }
            return true, scale, 0
        end

        local dt = now - tr.LastTime
        local dScale = tr.LastScale - scale
        if dt >= 0.08 and dScale > 0.002 then
            local rate = dScale / dt
            tr.EstRate = (tr.EstRate > 0) and (tr.EstRate * 0.65 + rate * 0.35) or rate
            tr.LastScale = scale
            tr.LastTime = now
        end
        local remSec = (tr.EstRate > 0.005) and (scale / tr.EstRate) or 0
        return true, scale, math.min(remSec, 99.9)
    end

    -- Tạo Floating ScreenGui
    local guiParent = (type(gethui) == "function" and gethui())
        or localPlr:FindFirstChildOfClass("PlayerGui")
        or game:GetService("CoreGui")

    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "ZEN_CooldownStatsHUD"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.Enabled = cfg.Enabled
    screenGui.Parent = guiParent
    Core.TrackInstance(screenGui)

    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainPanel"
    mainFrame.Size = UDim2.fromOffset(215, 0)
    mainFrame.Position = UDim2.fromOffset(cfg.PosX, cfg.PosY)
    mainFrame.BackgroundColor3 = Color3.fromRGB(13, 17, 26)
    mainFrame.BackgroundTransparency = 1 - cfg.Opacity
    mainFrame.BorderSizePixel = 0
    mainFrame.AutomaticSize = Enum.AutomaticSize.Y
    mainFrame.Parent = screenGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = mainFrame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(0, 229, 255)
    stroke.Transparency = 0.6
    stroke.Thickness = 1
    stroke.Parent = mainFrame

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 5)
    pad.PaddingBottom = UDim.new(0, 5)
    pad.PaddingLeft = UDim.new(0, 7)
    pad.PaddingRight = UDim.new(0, 7)
    pad.Parent = mainFrame

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 3)
    layout.Parent = mainFrame

    local header = Instance.new("TextLabel")
    header.Name = "Header"
    header.LayoutOrder = 0
    header.Size = UDim2.new(1, 0, 0, 15)
    header.BackgroundTransparency = 1
    header.Font = Enum.Font.GothamBold
    header.TextSize = 11
    header.TextXAlignment = Enum.TextXAlignment.Left
    header.TextColor3 = Color3.fromRGB(0, 229, 255)
    header.Text = "HỒI CHIÊU"
    header.Parent = mainFrame

    -- Dragging logic
    local dragging = false
    local dragStart, startPos
    Core.Connect(header.InputBegan, function(input)
        if cfg.LockPosition then
            return
        end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = mainFrame.Position
        end
    end)
    Core.Connect(UserInputService.InputChanged, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            local nx = math.floor(startPos.X.Offset + delta.X)
            local ny = math.floor(startPos.Y.Offset + delta.Y)
            mainFrame.Position = UDim2.fromOffset(nx, ny)
        end
    end)
    Core.Connect(UserInputService.InputEnded, function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
            cfg.PosX = mainFrame.Position.X.Offset
            cfg.PosY = mainFrame.Position.Y.Offset
            saveCfg()
        end
    end)

    local rowsContainer = Instance.new("Frame")
    rowsContainer.Name = "Rows"
    rowsContainer.LayoutOrder = 1
    rowsContainer.Size = UDim2.new(1, 0, 0, 0)
    rowsContainer.AutomaticSize = Enum.AutomaticSize.Y
    rowsContainer.BackgroundTransparency = 1
    rowsContainer.Parent = mainFrame

    local rowsLayout = Instance.new("UIListLayout")
    rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rowsLayout.Padding = UDim.new(0, 3)
    rowsLayout.Parent = rowsContainer

    local rowPool = {} -- [idx] = { Frame, Title, Chips = { [key] = { Box, Label } } }

    local function getOrCreateRow(idx)
        if rowPool[idx] then
            return rowPool[idx]
        end

        local row = Instance.new("Frame")
        row.Name = "WeaponRow_" .. idx
        row.LayoutOrder = idx
        row.Size = UDim2.new(1, 0, 0, 31)
        row.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
        row.BackgroundTransparency = 0.25
        row.BorderSizePixel = 0
        row.Parent = rowsContainer

        local rCorner = Instance.new("UICorner")
        rCorner.CornerRadius = UDim.new(0, 5)
        rCorner.Parent = row

        local title = Instance.new("TextLabel")
        title.Size = UDim2.new(1, -8, 0, 13)
        title.Position = UDim2.fromOffset(4, 1)
        title.BackgroundTransparency = 1
        title.Font = Enum.Font.GothamSemibold
        title.TextSize = 10
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextColor3 = Color3.fromRGB(235, 240, 250)
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = row

        local chipsBar = Instance.new("Frame")
        chipsBar.Size = UDim2.new(1, -8, 0, 14)
        chipsBar.Position = UDim2.fromOffset(4, 15)
        chipsBar.BackgroundTransparency = 1
        chipsBar.Parent = row

        local chipsLayout = Instance.new("UIListLayout")
        chipsLayout.FillDirection = Enum.FillDirection.Horizontal
        chipsLayout.Padding = UDim.new(0, 3)
        chipsLayout.Parent = chipsBar

        local chips = {}
        for i, key in ipairs(SKILL_KEYS) do
            local chip = Instance.new("Frame")
            chip.Name = key
            chip.LayoutOrder = i
            chip.Size = UDim2.new(0.19, -2, 1, 0)
            chip.BackgroundColor3 = Color3.fromRGB(26, 95, 68)
            chip.BorderSizePixel = 0
            chip.Parent = chipsBar

            local cCorner = Instance.new("UICorner")
            cCorner.CornerRadius = UDim.new(0, 3)
            cCorner.Parent = chip

            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.fromScale(1, 1)
            lbl.BackgroundTransparency = 1
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 9
            lbl.TextColor3 = Color3.fromRGB(240, 255, 245)
            lbl.Text = key .. ":OK"
            lbl.Parent = chip

            chips[key] = { Box = chip, Label = lbl }
        end

        rowPool[idx] = { Frame = row, Title = title, Chips = chips }
        return rowPool[idx]
    end

    -- UI Tab Controls
    Components.Toggle(tab, Core, "Hiện bảng hồi chiêu (HUD)", "Hiện bảng thống kê thời gian hồi chiêu nổi trên màn hình", cfg.Enabled, function(v)
        cfg.Enabled = v
        screenGui.Enabled = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Khóa vị trí bảng HUD", "Khóa vị trí bảng HUD để không kéo nhầm khi PvP", cfg.LockPosition, function(v)
        cfg.LockPosition = v
        saveCfg()
    end)

    Components.Slider(tab, Core, "Độ mờ nền bảng HUD", "Độ đậm nền bảng HUD", 0.35, 1.0, cfg.Opacity, 0.05, function(v)
        cfg.Opacity = v
        mainFrame.BackgroundTransparency = 1 - v
        saveCfg()
    end)

    Components.Button(tab, Core, "Đặt lại vị trí bảng HUD", "Đưa bảng HUD về vị trí mặc định bên trái màn hình", function()
        cfg.PosX = DEFAULT_CFG.PosX
        cfg.PosY = DEFAULT_CFG.PosY
        mainFrame.Position = UDim2.fromOffset(cfg.PosX, cfg.PosY)
        saveCfg()
    end)

    local lastUpdateAt = 0
    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed or not cfg.Enabled then
            return
        end
        local now = os.clock()
        if (now - lastUpdateAt) < 0.10 then
            return
        end
        lastUpdateAt = now

        local playerGui = localPlr:FindFirstChildOfClass("PlayerGui")
        local mainGui = playerGui and playerGui:FindFirstChild("Main")
        local skillsGui = mainGui and mainGui:FindFirstChild("Skills")

        local tools = getAllPlayerTools(localPlr)
        local usedCount = 0

        for idx, entry in ipairs(tools) do
            usedCount = idx
            local rowObj = getOrCreateRow(idx)
            rowObj.Frame.Visible = true
            local eqTag = entry.Equipped and " [ĐANG CẦM]" or ""
            rowObj.Title.Text = string.format("[%s] %s%s", entry.Category, entry.Tool.Name, eqTag)
            rowObj.Title.TextColor3 = entry.Equipped
                and Color3.fromRGB(0, 229, 255)
                or Color3.fromRGB(230, 236, 245)

            for _, key in ipairs(SKILL_KEYS) do
                local chip = rowObj.Chips[key]
                local onCd, scale, remSec = readSkillCooldown(skillsGui, entry.Tool.Name, key)
                if onCd == nil then
                    chip.Box.Visible = false
                else
                    chip.Box.Visible = true
                    if onCd then
                        chip.Box.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
                        chip.Label.TextColor3 = Color3.fromRGB(255, 235, 235)
                        if remSec > 0.1 then
                            chip.Label.Text = string.format("%s:%.1fs", key, remSec)
                        else
                            chip.Label.Text = string.format("%s:%d%%", key, math.floor(scale * 100))
                        end
                    else
                        chip.Box.BackgroundColor3 = Color3.fromRGB(28, 110, 74)
                        chip.Label.TextColor3 = Color3.fromRGB(225, 255, 240)
                        chip.Label.Text = key .. ":OK"
                    end
                end
            end
        end

        -- Thêm dòng SORU (FlashstepCooldown)
        usedCount += 1
        local soruRow = getOrCreateRow(usedCount)
        soruRow.Frame.Visible = true
        soruRow.Title.Text = "[SORU] Tốc Biến (R)"
        soruRow.Title.TextColor3 = Color3.fromRGB(192, 132, 252)

        local char = localPlr.Character
        local fsCd = char and tonumber(char:GetAttribute("FlashstepCooldown")) or 0
        for idxKey, key in ipairs(SKILL_KEYS) do
            local chip = soruRow.Chips[key]
            if idxKey == 1 then
                chip.Box.Visible = true
                if fsCd > 0.1 then
                    chip.Box.BackgroundColor3 = Color3.fromRGB(165, 52, 58)
                    chip.Label.TextColor3 = Color3.fromRGB(255, 235, 235)
                    chip.Label.Text = string.format("R:%.1fs", fsCd)
                else
                    chip.Box.BackgroundColor3 = Color3.fromRGB(28, 110, 74)
                    chip.Label.TextColor3 = Color3.fromRGB(225, 255, 240)
                    chip.Label.Text = "R:OK"
                end
            else
                chip.Box.Visible = false
            end
        end

        for i = usedCount + 1, #rowPool do
            rowPool[i].Frame.Visible = false
        end
    end)

    Core.OnCleanup(function()
        if screenGui and screenGui.Parent then
            pcall(function() screenGui:Destroy() end)
        end
    end)

    Core.SetModuleStatus("CooldownHUD", true, "Đã tải v1 (Hiển thị hồi chiêu)")
end

return CooldownHUD
end)

-- ======================================================================
-- MODULE: CustomComboBuilder
-- ======================================================================
__define("CustomComboBuilder", function()
--[[
    ZEN HUB - CustomComboBuilder.lua
    Trách nhiệm: Trình tạo Combo Macro động (Khối Chiêu BLOCK 1..N + Hành Động Phụ) bằng tiếng Việt trên ZenUI.
    Lưu cấu hình tại ZenHub/customcombo_builder_v3.json và đồng bộ sang AutoCombo qua __ZEN_APPLY_CUSTOM_COMBO.
]]

local CustomComboBuilder = {}

local CONFIG_PATH = "ZenHub/customcombo_builder_v3.json"

local WEAPON_OPTIONS = {
    "Melee",
    "Fruit",
    "Sword",
    "Gun",
}

local SKILL_OPTIONS = {
    "M1",
    "Z",
    "X",
    "C",
    "V",
    "F",
}

local MODE_OPTIONS = {
    "CHẠM",
    "HOLD",
}

local BACKUP_OPTIONS = {
    "Không Có",
    "Melee:Z",
    "Melee:X",
    "Melee:C",
    "Fruit:Z",
    "Fruit:X",
    "Sword:Z",
    "Sword:X",
    "Gun:Z",
    "Gun:X",
}

local function createDefaultSlot(index)
    return {
        Name = "Combo Slot " .. tostring(index),
        ExtraActions = {
            SoruAim = false,
            RaceV3 = false,
            BlockM1 = false,
        },
        Blocks = {},
    }
end

local function createDefaultBlock()
    return {
        Enabled = true,
        Mode = "CHẠM",
        Hold = 0.5,
        Weapon = "Melee",
        Skill = "Z",
        Jumps = 0,
        Backup = "Không Có",
        Delay = 0.08,
        soruAim = false,
        raceV3 = false,
        m1 = false,
    }
end

local function normalizeBlock(raw)
    local b = createDefaultBlock()
    if type(raw) ~= "table" then
        return b
    end
    b.Enabled = raw.Enabled ~= false
    b.Mode = (raw.Mode == "HOLD") and "HOLD" or "CHẠM"
    b.Hold = math.clamp(tonumber(raw.Hold) or 0.5, 0.1, 3.0)
    b.Weapon = table.find(WEAPON_OPTIONS, raw.Weapon) and raw.Weapon or "Melee"
    b.Skill = table.find(SKILL_OPTIONS, raw.Skill) and raw.Skill or "Z"
    b.Jumps = math.clamp(math.floor((tonumber(raw.Jumps) or 0) + 0.5), 0, 3)
    b.Backup = table.find(BACKUP_OPTIONS, raw.Backup) and raw.Backup or "Không Có"
    b.Delay = math.clamp(tonumber(raw.Delay) or 0.08, 0.02, 1.50)
    b.soruAim = (raw.soruAim == true) or (raw.SoruAim == true)
    b.raceV3 = (raw.raceV3 == true) or (raw.RaceV3 == true)
    b.m1 = (raw.m1 == true) or (raw.M1 == true)
    return b
end

local function normalizeSlot(raw, index)
    local s = createDefaultSlot(index)
    if type(raw) ~= "table" then
        return s
    end
    if type(raw.Name) == "string" and #raw.Name > 0 then
        s.Name = raw.Name
    end
    if type(raw.ExtraActions) == "table" then
        s.ExtraActions.SoruAim = raw.ExtraActions.SoruAim == true
        s.ExtraActions.RaceV3 = raw.ExtraActions.RaceV3 == true
        s.ExtraActions.BlockM1 = raw.ExtraActions.BlockM1 == true
    end
    if type(raw.Blocks) == "table" then
        for _, blk in ipairs(raw.Blocks) do
            table.insert(s.Blocks, normalizeBlock(blk))
        end
    end
    return s
end

local function formatStepToken(block)
    local weapon = block.Weapon or "Melee"
    local keyToken = block.Skill or "Z"
    if block.Mode == "HOLD" and keyToken ~= "M1" then
        local holdSec = math.max(0.1, tonumber(block.Hold) or 0.5)
        return string.format("%s:%s:%.1f", weapon, keyToken, holdSec)
    end
    return string.format("%s:%s", weapon, keyToken)
end

local function markDynamic(obj)
    if type(obj) == "table" and obj.Frame and type(obj.Frame.SetAttribute) == "function" then
        obj.Frame:SetAttribute("ZenDynamic", true)
    end
    return obj
end

function CustomComboBuilder.Build(tabOrProxy, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local ComboShare = ctx.ComboShare

    local tab = (type(tabOrProxy) == "table" and tabOrProxy._container) or tabOrProxy

    local cfg = {
        ConfigVersion = 4,
        ActiveSlot = 0,
        Slots = {},
    }

    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and type(saved.Slots) == "table" then
        local ver = tonumber(saved.ConfigVersion)
        if ver == 4 then
            for i = 1, #saved.Slots do
                if type(saved.Slots[i]) == "table" then
                    table.insert(cfg.Slots, normalizeSlot(saved.Slots[i], #cfg.Slots + 1))
                end
            end
            if #cfg.Slots > 0 then
                cfg.ActiveSlot = math.clamp(math.floor(tonumber(saved.ActiveSlot) or 1), 1, #cfg.Slots)
            end
        elseif ver == 3 then
            -- Di chuyển từ v3: chỉ giữ lại các slot thực sự có khối chiêu
            for i = 1, #saved.Slots do
                local s = saved.Slots[i]
                if type(s) == "table" and type(s.Blocks) == "table" and #s.Blocks > 0 then
                    table.insert(cfg.Slots, normalizeSlot(s, #cfg.Slots + 1))
                end
            end
            if #cfg.Slots > 0 then
                cfg.ActiveSlot = 1
            end
        end
    end

    local function getActiveSlot()
        if #cfg.Slots == 0 then
            cfg.ActiveSlot = 0
            return nil, 0
        end
        local idx = math.clamp(math.floor(tonumber(cfg.ActiveSlot) or 1), 1, #cfg.Slots)
        cfg.ActiveSlot = idx
        return cfg.Slots[idx], idx
    end

    local function saveCfg()
        cfg.ConfigVersion = 4
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local function buildSequencePayload(slot)
        local tokens = {}
        local perStepDelays = {}
        local stepMetas = {}
        local extra = slot.ExtraActions or {}

        local function pushStep(token, delayVal, meta)
            table.insert(tokens, token)
            table.insert(perStepDelays, delayVal)
            table.insert(stepMetas, meta)
        end

        for i, block in ipairs(slot.Blocks) do
            if block.Enabled ~= false then
                local delayVal = tonumber(block.Delay) or 0.08
                pushStep(formatStepToken(block), delayVal, {
                    Type = "SkillBlock",
                    BlockIndex = i,
                    Weapon = block.Weapon,
                    Skill = block.Skill,
                    Mode = block.Mode,
                    Hold = block.Hold,
                    Jumps = tonumber(block.Jumps) or 0,
                    Backup = block.Backup or "Không Có",
                    Delay = delayVal,
                    soruAim = (extra.SoruAim == true) and (block.soruAim == true),
                    raceV3 = (extra.RaceV3 == true) and (block.raceV3 == true),
                    m1 = (extra.BlockM1 == true) and (block.m1 == true),
                })
            end
        end

        local seqText = table.concat(tokens, ", ")
        local blockMeta = {
            SlotIndex = cfg.ActiveSlot,
            SlotName = slot.Name,
            ExtraActions = {
                SoruAim = extra.SoruAim == true,
                RaceV3 = extra.RaceV3 == true,
                BlockM1 = extra.BlockM1 == true,
            },
            Steps = stepMetas,
            Backup = stepMetas,
            Jumps = stepMetas,
        }

        return seqText, perStepDelays, blockMeta
    end

    local slotStatusCard
    local soruAimToggle
    local raceV3Toggle
    local blockM1Toggle

    local function refreshSlotStatusCard()
        if not slotStatusCard then
            return
        end
        local slot, idx = getActiveSlot()
        if not slot then
            Components.UpdateParagraph(
                slotStatusCard,
                Core,
                "Chưa Có Combo Nào (0/0)",
                "Nhấn '+ Thêm Slot Combo' bên dưới để tạo combo mới và đặt tên."
            )
            return
        end
        local enabledCount = 0
        for _, b in ipairs(slot.Blocks) do
            if b.Enabled ~= false then
                enabledCount += 1
            end
        end
        local extras = {}
        if slot.ExtraActions.SoruAim then table.insert(extras, "SORU AIM") end
        if slot.ExtraActions.RaceV3 then table.insert(extras, "RACE V3") end
        if slot.ExtraActions.BlockM1 then table.insert(extras, "BLOCK M1") end
        local extraText = (#extras > 0) and table.concat(extras, " • ") or "Không có"

        local seqText = buildSequencePayload(slot)
        local previewText = (#seqText > 0) and seqText or "(Chưa có khối chiêu nào đang bật)"

        Components.UpdateParagraph(
            slotStatusCard,
            Core,
            string.format("Combo %d/%d: %s", idx, #cfg.Slots, tostring(slot.Name)),
            string.format("Khối bật: %d/%d | Phụ: %s\nChuỗi: %s", enabledCount, #slot.Blocks, extraText, previewText)
        )
    end

    local function syncToAutoCombo(showNotify)
        local slot, idx = getActiveSlot()
        if not slot then
            if showNotify then
                Components.Notify(Library, Core, "Tạo Combo Riêng", "Chưa có combo nào! Hãy nhấn '+ Thêm Slot Combo' để tạo mới.", 3)
            end
            return
        end
        local seqText, perStepDelays, blockMeta = buildSequencePayload(slot)
        if #seqText == 0 then
            if showNotify then
                Components.Notify(Library, Core, "Tạo Combo Riêng", "Combo '" .. tostring(slot.Name) .. "' chưa có khối chiêu hoặc hành động phụ nào đang bật!", 3)
            end
            return
        end

        local genv = type(getgenv) == "function" and getgenv() or {}
        genv.__ZEN_CUSTOM_STEP_DELAYS = perStepDelays
        genv.__ZEN_CUSTOM_BLOCK_META = blockMeta
        if type(genv.__ZEN_APPLY_CUSTOM_COMBO) == "function" then
            genv.__ZEN_APPLY_CUSTOM_COMBO(seqText, perStepDelays, blockMeta)
        end

        if showNotify then
            Components.Notify(
                Library,
                Core,
                "Tạo Combo Riêng",
                string.format("Đã áp dụng Slot %d (%s) với %d bước vào Combo!", idx, tostring(slot.Name), #perStepDelays),
                3
            )
        end
    end

    local rebuildAllBlocks
    local extraRowRefreshers = {}

    local function refreshAllExtraRows()
        for _, fn in ipairs(extraRowRefreshers) do
            pcall(fn)
        end
    end

    local function clearDynamicCards()
        table.clear(extraRowRefreshers)
        if tab and type(tab.ClearDynamicCards) == "function" then
            pcall(function()
                tab:ClearDynamicCards()
            end)
        end
    end

    local function buildBlockCard(index)
        local slot = getActiveSlot()
        if not slot then
            return
        end
        local block = slot.Blocks[index]
        if not block then
            return
        end

        local parentScroll = (tab and type(tab.GetContainer) == "function" and tab:GetContainer()) or nil
        if not parentScroll then
            return
        end

        local DELAY_PRESETS = { 0.02, 0.05, 0.08, 0.12, 0.18, 0.25, 0.35, 0.50, 0.80, 1.20 }
        local HOLD_PRESETS = { 0.1, 0.2, 0.3, 0.5, 0.8, 1.0, 1.5, 2.0, 3.0 }

        local function nextInList(list, curVal)
            for idx, v in ipairs(list) do
                if v == curVal then
                    return list[(idx % #list) + 1]
                end
            end
            return list[1]
        end

        local function nextNearest(list, curVal)
            local bestIdx = 1
            local bestDiff = math.huge
            for idx, v in ipairs(list) do
                local d = math.abs(v - (tonumber(curVal) or 0))
                if d < bestDiff then
                    bestDiff = d
                    bestIdx = idx
                end
            end
            return list[(bestIdx % #list) + 1]
        end

        local card = Instance.new("Frame")
        card.Name = "CompactSkillBlock_" .. tostring(index)
        card.Size = UDim2.new(1, 0, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = Color3.fromHex("#151024")
        card.BackgroundTransparency = 0.18
        card:SetAttribute("ZenDynamic", true)
        card.Parent = parentScroll

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 9)
        corner.Parent = card

        local stroke = Instance.new("UIStroke")
        stroke.Color = (block.Enabled ~= false) and Color3.fromHex("#5B4499") or Color3.fromHex("#2D234A")
        stroke.Thickness = 1
        stroke.Transparency = 0.25
        stroke.Parent = card

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 6)
        pad.PaddingBottom = UDim.new(0, 6)
        pad.PaddingLeft = UDim.new(0, 8)
        pad.PaddingRight = UDim.new(0, 8)
        pad.Parent = card

        local listLayout = Instance.new("UIListLayout")
        listLayout.SortOrder = Enum.SortOrder.LayoutOrder
        listLayout.Padding = UDim.new(0, 4)
        listLayout.Parent = card

        -- Row 1: Header + Enable Toggle + Delete
        local row1 = Instance.new("Frame")
        row1.LayoutOrder = 1
        row1.Size = UDim2.new(1, 0, 0, 22)
        row1.BackgroundTransparency = 1
        row1.Parent = card

        local headerLbl = Instance.new("TextLabel")
        headerLbl.Size = UDim2.new(1, -96, 1, 0)
        headerLbl.BackgroundTransparency = 1
        headerLbl.Font = Enum.Font.GothamBold
        headerLbl.TextColor3 = Color3.fromHex("#C4B5FD")
        headerLbl.TextSize = 11
        headerLbl.TextXAlignment = Enum.TextXAlignment.Left
        headerLbl.TextTruncate = Enum.TextTruncate.AtEnd
        headerLbl.Parent = row1

        local function updateHeader()
            local stText = (block.Enabled ~= false) and "BẬT" or "TẮT"
            headerLbl.Text = string.format("#%d • %s:%s [%s]", index, tostring(block.Weapon), tostring(block.Skill), stText)
            stroke.Color = (block.Enabled ~= false) and Color3.fromHex("#5B4499") or Color3.fromHex("#2D234A")
        end
        updateHeader()

        local toggleBtn = Instance.new("TextButton")
        toggleBtn.AnchorPoint = Vector2.new(1, 0.5)
        toggleBtn.Position = UDim2.new(1, -46, 0.5, 0)
        toggleBtn.Size = UDim2.fromOffset(42, 20)
        toggleBtn.BackgroundColor3 = (block.Enabled ~= false) and Color3.fromHex("#6D28D9") or Color3.fromHex("#251D3D")
        toggleBtn.AutoButtonColor = false
        toggleBtn.Font = Enum.Font.GothamBold
        toggleBtn.Text = (block.Enabled ~= false) and "ON" or "OFF"
        toggleBtn.TextColor3 = Color3.fromHex("#F8FAFC")
        toggleBtn.TextSize = 10
        toggleBtn.Parent = row1
        local tc = Instance.new("UICorner")
        tc.CornerRadius = UDim.new(0, 6)
        tc.Parent = toggleBtn

        toggleBtn.MouseButton1Click:Connect(function()
            block.Enabled = not (block.Enabled ~= false)
            toggleBtn.BackgroundColor3 = block.Enabled and Color3.fromHex("#6D28D9") or Color3.fromHex("#251D3D")
            toggleBtn.Text = block.Enabled and "ON" or "OFF"
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)

        local delBtn = Instance.new("TextButton")
        delBtn.AnchorPoint = Vector2.new(1, 0.5)
        delBtn.Position = UDim2.new(1, 0, 0.5, 0)
        delBtn.Size = UDim2.fromOffset(42, 20)
        delBtn.BackgroundColor3 = Color3.fromHex("#3B1622")
        delBtn.AutoButtonColor = false
        delBtn.Font = Enum.Font.GothamBold
        delBtn.Text = "Xóa"
        delBtn.TextColor3 = Color3.fromHex("#FCA5A5")
        delBtn.TextSize = 10
        delBtn.Parent = row1
        local dc = Instance.new("UICorner")
        dc.CornerRadius = UDim.new(0, 6)
        dc.Parent = delBtn

        delBtn.MouseButton1Click:Connect(function()
            local removeIdx = nil
            for idx, blk in ipairs(slot.Blocks) do
                if blk == block then
                    removeIdx = idx
                    break
                end
            end
            if removeIdx then
                table.remove(slot.Blocks, removeIdx)
                saveCfg()
                refreshSlotStatusCard()
                task.defer(rebuildAllBlocks)
            end
        end)

        local function makeChipRow(order)
            local r = Instance.new("Frame")
            r.LayoutOrder = order
            r.Size = UDim2.new(1, 0, 0, 24)
            r.BackgroundTransparency = 1
            r.Parent = card
            local rl = Instance.new("UIListLayout")
            rl.FillDirection = Enum.FillDirection.Horizontal
            rl.VerticalAlignment = Enum.VerticalAlignment.Center
            rl.Padding = UDim.new(0, 4)
            rl.Parent = r
            return r
        end

        local function makeChip(parentRow, order, scaleW, text, onClick)
            local b = Instance.new("TextButton")
            b.LayoutOrder = order
            b.Size = UDim2.new(scaleW, -3, 1, 0)
            b.BackgroundColor3 = Color3.fromHex("#0B0814")
            b.BackgroundTransparency = 0.1
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamMedium
            b.Text = text
            b.TextColor3 = Color3.fromHex("#E2E8F0")
            b.TextSize = 10.5
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.Parent = parentRow
            local bc = Instance.new("UICorner")
            bc.CornerRadius = UDim.new(0, 6)
            bc.Parent = b
            local bs = Instance.new("UIStroke")
            bs.Color = Color3.fromHex("#2D234A")
            bs.Thickness = 1
            bs.Parent = b
            b.MouseButton1Click:Connect(function()
                onClick(b)
            end)
            return b
        end

        -- Row 2: Mode | Weapon | Skill
        local row2 = makeChipRow(2)
        makeChip(row2, 1, 0.33, "Kiểu: " .. tostring(block.Mode), function(btn)
            block.Mode = nextInList(MODE_OPTIONS, block.Mode)
            btn.Text = "Kiểu: " .. tostring(block.Mode)
            saveCfg()
            refreshSlotStatusCard()
            task.defer(rebuildAllBlocks)
        end)
        makeChip(row2, 2, 0.34, "Vũ khí: " .. tostring(block.Weapon), function(btn)
            block.Weapon = nextInList(WEAPON_OPTIONS, block.Weapon)
            btn.Text = "Vũ khí: " .. tostring(block.Weapon)
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)
        makeChip(row2, 3, 0.33, "Chiêu: " .. tostring(block.Skill), function(btn)
            block.Skill = nextInList(SKILL_OPTIONS, block.Skill)
            btn.Text = "Chiêu: " .. tostring(block.Skill)
            saveCfg()
            updateHeader()
            refreshSlotStatusCard()
        end)

        -- Row 3: Jumps | Backup | Delay | (Optional Hold)
        local row3 = makeChipRow(3)
        local isHold = (block.Mode == "HOLD")
        local wMain = isHold and 0.25 or 0.33
        local wMid = isHold and 0.25 or 0.34

        makeChip(row3, 1, wMain, "Nhảy: " .. tostring(tonumber(block.Jumps) or 0), function(btn)
            block.Jumps = ((tonumber(block.Jumps) or 0) + 1) % 4
            btn.Text = "Nhảy: " .. tostring(block.Jumps)
            saveCfg()
            syncToAutoCombo(false)
        end)
        makeChip(row3, 2, wMid, "Phụ: " .. tostring(block.Backup), function(btn)
            block.Backup = nextInList(BACKUP_OPTIONS, block.Backup)
            btn.Text = "Phụ: " .. tostring(block.Backup)
            saveCfg()
        end)
        makeChip(row3, 3, wMain, string.format("Trễ: %.2fs", tonumber(block.Delay) or 0.08), function(btn)
            block.Delay = nextNearest(DELAY_PRESETS, block.Delay)
            btn.Text = string.format("Trễ: %.2fs", block.Delay)
            saveCfg()
        end)
        if isHold then
            makeChip(row3, 4, 0.25, string.format("Giữ: %.1fs", tonumber(block.Hold) or 0.5), function(btn)
                block.Hold = nextNearest(HOLD_PRESETS, block.Hold)
                btn.Text = string.format("Giữ: %.1fs", block.Hold)
                saveCfg()
                refreshSlotStatusCard()
            end)
        end

        -- Row 4 (compact 20px mini-row): [Soru] [V3] [M1] (shown only when corresponding master toggle is ON)
        local rowExtra = Instance.new("Frame")
        rowExtra.LayoutOrder = 4
        rowExtra.Size = UDim2.new(1, 0, 0, 20)
        rowExtra.BackgroundTransparency = 1
        rowExtra.Parent = card
        local rowExtraLayout = Instance.new("UIListLayout")
        rowExtraLayout.FillDirection = Enum.FillDirection.Horizontal
        rowExtraLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        rowExtraLayout.Padding = UDim.new(0, 4)
        rowExtraLayout.Parent = rowExtra

        local function makeMiniExtra(order, label, fieldName)
            local b = Instance.new("TextButton")
            b.LayoutOrder = order
            b.Size = UDim2.new(0.33, -3, 1, 0)
            b.AutoButtonColor = false
            b.Font = Enum.Font.GothamBold
            b.TextSize = 9.5
            b.TextTruncate = Enum.TextTruncate.AtEnd
            b.Parent = rowExtra
            local bc = Instance.new("UICorner")
            bc.CornerRadius = UDim.new(0, 5)
            bc.Parent = b
            local bs = Instance.new("UIStroke")
            bs.Thickness = 1
            bs.Parent = b

            local function paintMini()
                local active = block[fieldName] == true
                b.Text = active and (label .. " ✓") or label
                b.BackgroundColor3 = active and Color3.fromHex("#5B21B6") or Color3.fromHex("#0B0814")
                b.BackgroundTransparency = active and 0.12 or 0.18
                b.TextColor3 = active and Color3.fromHex("#F5F3FF") or Color3.fromHex("#94A3B8")
                bs.Color = active and Color3.fromHex("#C4B5FD") or Color3.fromHex("#2D234A")
            end

            b.MouseButton1Click:Connect(function()
                block[fieldName] = not (block[fieldName] == true)
                paintMini()
                saveCfg()
                refreshSlotStatusCard()
                syncToAutoCombo(false)
            end)
            paintMini()
            return b, paintMini
        end

        local soruBtn, paintSoru = makeMiniExtra(1, "Soru", "soruAim")
        local v3Btn, paintV3 = makeMiniExtra(2, "V3", "raceV3")
        local m1Btn, paintM1 = makeMiniExtra(3, "M1", "m1")

        local function refreshThisExtraRow()
            local curSlot = getActiveSlot()
            local curExtra = curSlot.ExtraActions or {}
            local sOn = curExtra.SoruAim == true
            local vOn = curExtra.RaceV3 == true
            local mOn = curExtra.BlockM1 == true
            local countOn = (sOn and 1 or 0) + (vOn and 1 or 0) + (mOn and 1 or 0)

            soruBtn.Visible = sOn
            v3Btn.Visible = vOn
            m1Btn.Visible = mOn
            rowExtra.Visible = countOn > 0

            if countOn > 0 then
                local w = (countOn == 1 and 1) or (countOn == 2 and 0.5) or 0.33
                local pad = (countOn == 1) and 0 or -3
                soruBtn.Size = UDim2.new(w, pad, 1, 0)
                v3Btn.Size = UDim2.new(w, pad, 1, 0)
                m1Btn.Size = UDim2.new(countOn == 3 and 0.34 or w, pad, 1, 0)
            end
            paintSoru()
            paintV3()
            paintM1()
        end

        refreshThisExtraRow()
        table.insert(extraRowRefreshers, refreshThisExtraRow)
    end

    rebuildAllBlocks = function()
        clearDynamicCards()
        local slot = getActiveSlot()
        if slot then
            for i = 1, #slot.Blocks do
                buildBlockCard(i)
            end
        end
        refreshSlotStatusCard()
    end

    local pendingImportSlot = nil
    local shareStatusCard = nil
    local slotSelectorDropdown = nil
    local activeNewSlotGui = nil

    local function resolveModalParent()
        if type(gethui) == "function" then
            local okH, hui = pcall(gethui)
            if okH and hui then
                return hui
            end
        end
        local plrs = game:GetService("Players")
        local lp = plrs.LocalPlayer
        local pg = lp and lp:FindFirstChildOfClass("PlayerGui")
        if pg then
            return pg
        end
        return game:GetService("CoreGui")
    end

    local function closeNewSlotModal()
        if activeNewSlotGui then
            pcall(function()
                activeNewSlotGui:Destroy()
            end)
            activeNewSlotGui = nil
        end
    end
    Core.OnCleanup(closeNewSlotModal)

    local function buildSlotDropdownOptions()
        if #cfg.Slots == 0 then
            return { "Chưa có combo nào" }
        end
        local opts = {}
        for i, s in ipairs(cfg.Slots) do
            table.insert(opts, string.format("%d. %s", i, tostring(s.Name or ("Combo " .. i))))
        end
        return opts
    end

    local function refreshSlotSelectorDropdown()
        if not slotSelectorDropdown then
            return
        end
        local opts = buildSlotDropdownOptions()
        if type(slotSelectorDropdown.Refresh) == "function" then
            pcall(function()
                slotSelectorDropdown:Refresh(opts, false)
            end)
        end
        local _, idx = getActiveSlot()
        local targetOpt = (idx > 0 and opts[idx]) or opts[1]
        if targetOpt and type(slotSelectorDropdown.Set) == "function" then
            pcall(function()
                slotSelectorDropdown:Set(targetOpt, true)
            end)
        end
    end

    local function switchToSlot(slotIndex, silentNotify)
        pendingImportSlot = nil
        if #cfg.Slots == 0 then
            cfg.ActiveSlot = 0
            saveCfg()
            refreshSlotSelectorDropdown()
            if soruAimToggle and type(soruAimToggle.Set) == "function" then
                soruAimToggle:Set(false, true)
            end
            if raceV3Toggle and type(raceV3Toggle.Set) == "function" then
                raceV3Toggle:Set(false, true)
            end
            if blockM1Toggle and type(blockM1Toggle.Set) == "function" then
                blockM1Toggle:Set(false, true)
            end
            rebuildAllBlocks()
            return
        end

        cfg.ActiveSlot = math.clamp(math.floor(tonumber(slotIndex) or 1), 1, #cfg.Slots)
        saveCfg()
        refreshSlotSelectorDropdown()
        local slot = getActiveSlot()

        if soruAimToggle and type(soruAimToggle.Set) == "function" then
            soruAimToggle:Set(slot.ExtraActions.SoruAim == true, true)
        end
        if raceV3Toggle and type(raceV3Toggle.Set) == "function" then
            raceV3Toggle:Set(slot.ExtraActions.RaceV3 == true, true)
        end
        if blockM1Toggle and type(blockM1Toggle.Set) == "function" then
            blockM1Toggle:Set(slot.ExtraActions.BlockM1 == true, true)
        end

        rebuildAllBlocks()
        syncToAutoCombo(false)
        if not silentNotify then
            Components.Notify(Library, Core, "Tạo Combo Riêng", string.format("Đã chọn Combo %d: %s", cfg.ActiveSlot, tostring(slot.Name)), 2)
        end
    end

    local function openNewSlotModal()
        closeNewSlotModal()
        local parentGui = resolveModalParent()
        if not parentGui then
            return
        end
        local prev = parentGui:FindFirstChild("ZenNewSlotNameModal")
        if prev then
            prev:Destroy()
        end

        local modalGui = Instance.new("ScreenGui")
        modalGui.Name = "ZenNewSlotNameModal"
        modalGui.ResetOnSpawn = false
        modalGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        modalGui.DisplayOrder = 145
        modalGui.Parent = parentGui
        Core.TrackInstance(modalGui)
        activeNewSlotGui = modalGui

        local backdrop = Instance.new("TextButton")
        backdrop.Name = "Backdrop"
        backdrop.Size = UDim2.fromScale(1, 1)
        backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
        backdrop.BackgroundTransparency = 0.45
        backdrop.BorderSizePixel = 0
        backdrop.AutoButtonColor = false
        backdrop.Text = ""
        backdrop.Parent = modalGui

        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local modalW = math.min(360, math.max(280, math.floor(vp.X - 32)))
        local modalH = 186

        local card = Instance.new("Frame")
        card.Name = "NewSlotCard"
        card.AnchorPoint = Vector2.new(0.5, 0.5)
        card.Position = UDim2.fromScale(0.5, 0.5)
        card.Size = UDim2.fromOffset(modalW, modalH)
        card.BackgroundColor3 = Color3.fromHex("#0D0A16")
        card.BackgroundTransparency = 0.06
        card.BorderSizePixel = 0
        card.Parent = modalGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 14)
        corner.Parent = card

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromHex("#A855F7")
        stroke.Thickness = 1.3
        stroke.Transparency = 0.2
        stroke.Parent = card

        local pad = Instance.new("UIPadding")
        pad.PaddingTop = UDim.new(0, 14)
        pad.PaddingBottom = UDim.new(0, 14)
        pad.PaddingLeft = UDim.new(0, 16)
        pad.PaddingRight = UDim.new(0, 16)
        pad.Parent = card

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Size = UDim2.new(1, 0, 0, 22)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.Text = "Đặt Tên Slot Combo Mới"
        titleLbl.TextColor3 = Color3.fromHex("#F5F3FF")
        titleLbl.TextSize = 14
        titleLbl.TextXAlignment = Enum.TextXAlignment.Left
        titleLbl.Parent = card

        local subLbl = Instance.new("TextLabel")
        subLbl.Position = UDim2.fromOffset(0, 24)
        subLbl.Size = UDim2.new(1, 0, 0, 16)
        subLbl.BackgroundTransparency = 1
        subLbl.Font = Enum.Font.GothamMedium
        subLbl.Text = "Nhập tên gợi nhớ cho combo mới của bạn:"
        subLbl.TextColor3 = Color3.fromHex("#C4B5FD")
        subLbl.TextSize = 11
        subLbl.TextXAlignment = Enum.TextXAlignment.Left
        subLbl.Parent = card

        local inputBox = Instance.new("TextBox")
        inputBox.Position = UDim2.fromOffset(0, 50)
        inputBox.Size = UDim2.new(1, 0, 0, 38)
        inputBox.BackgroundColor3 = Color3.fromHex("#151024")
        inputBox.BorderSizePixel = 0
        inputBox.ClearTextOnFocus = false
        inputBox.Font = Enum.Font.GothamMedium
        inputBox.PlaceholderText = "Ví dụ: Godhuman + CDK..."
        inputBox.PlaceholderColor3 = Color3.fromHex("#7C6F9C")
        inputBox.Text = ""
        inputBox.TextColor3 = Color3.fromHex("#F5F3FF")
        inputBox.TextSize = 13
        inputBox.TextXAlignment = Enum.TextXAlignment.Left
        inputBox.Parent = card

        local ic = Instance.new("UICorner")
        ic.CornerRadius = UDim.new(0, 8)
        ic.Parent = inputBox

        local is = Instance.new("UIStroke")
        is.Color = Color3.fromHex("#3B2D63")
        is.Thickness = 1
        is.Parent = inputBox

        local ip = Instance.new("UIPadding")
        ip.PaddingLeft = UDim.new(0, 10)
        ip.PaddingRight = UDim.new(0, 10)
        ip.Parent = inputBox

        local btnRow = Instance.new("Frame")
        btnRow.Position = UDim2.fromOffset(0, 104)
        btnRow.Size = UDim2.new(1, 0, 0, 36)
        btnRow.BackgroundTransparency = 1
        btnRow.Parent = card

        local confirmBtn = Instance.new("TextButton")
        confirmBtn.Size = UDim2.new(0.56, -4, 1, 0)
        confirmBtn.BackgroundColor3 = Color3.fromHex("#6D28D9")
        confirmBtn.AutoButtonColor = false
        confirmBtn.Font = Enum.Font.GothamBold
        confirmBtn.Text = "Tạo Combo"
        confirmBtn.TextColor3 = Color3.fromHex("#FFFFFF")
        confirmBtn.TextSize = 12.5
        confirmBtn.Parent = btnRow

        local cbc = Instance.new("UICorner")
        cbc.CornerRadius = UDim.new(0, 8)
        cbc.Parent = confirmBtn

        local cancelBtn = Instance.new("TextButton")
        cancelBtn.Position = UDim2.new(0.56, 4, 0, 0)
        cancelBtn.Size = UDim2.new(0.44, -4, 1, 0)
        cancelBtn.BackgroundColor3 = Color3.fromHex("#2B121B")
        cancelBtn.AutoButtonColor = false
        cancelBtn.Font = Enum.Font.GothamBold
        cancelBtn.Text = "Hủy"
        cancelBtn.TextColor3 = Color3.fromHex("#FCA5A5")
        cancelBtn.TextSize = 12.5
        cancelBtn.Parent = btnRow

        local xbc = Instance.new("UICorner")
        xbc.CornerRadius = UDim.new(0, 8)
        xbc.Parent = cancelBtn

        local submitted = false
        local function submitName()
            if submitted then
                return
            end
            submitted = true
            local raw = tostring(inputBox.Text or ""):gsub("^%s+", ""):gsub("%s+$", "")
            local newIdx = #cfg.Slots + 1
            local finalName = (#raw > 0) and raw or ("Combo " .. newIdx)
            local newSlot = createDefaultSlot(newIdx)
            newSlot.Name = finalName
            table.insert(cfg.Slots, newSlot)
            closeNewSlotModal()
            switchToSlot(newIdx)
        end

        confirmBtn.MouseButton1Click:Connect(submitName)
        confirmBtn.Activated:Connect(submitName)
        inputBox.FocusLost:Connect(function(enterPressed)
            if enterPressed then
                submitName()
            end
        end)
        cancelBtn.MouseButton1Click:Connect(closeNewSlotModal)
        cancelBtn.Activated:Connect(closeNewSlotModal)
        backdrop.MouseButton1Click:Connect(closeNewSlotModal)
        task.defer(function()
            pcall(function()
                inputBox:CaptureFocus()
            end)
        end)
    end

    -- 1. Quản lý Combo Riêng (không giới hạn số lượng, mặc định trống)
    Components.Section(tab, Core, "Quản Lý Combo Riêng")
    slotStatusCard = Components.Paragraph(tab, Core, "Chưa Có Combo Nào (0/0)", "Đang tải...")

    Components.Button(tab, Core, "+ Thêm Slot Combo", "Tạo một combo mới và đặt tên riêng", function()
        openNewSlotModal()
    end)

    local initialOpts = buildSlotDropdownOptions()
    local initialSlot, initialIdx = getActiveSlot()
    local initialOpt = (initialIdx > 0 and initialOpts[initialIdx]) or initialOpts[1]

    slotSelectorDropdown = Components.Dropdown(tab, Core, "Chọn Slot Combo", "Chọn combo để chỉnh sửa và áp dụng", initialOpts, initialOpt, function(selectedVal)
        if #cfg.Slots == 0 then
            return
        end
        local parsedIdx = tonumber(tostring(selectedVal or ""):match("^(%d+)%."))
        if parsedIdx and cfg.Slots[parsedIdx] then
            switchToSlot(parsedIdx)
        end
    end)

    Components.Button(tab, Core, "Xóa Slot Đang Chọn", "Xóa combo hiện tại khỏi danh sách", function()
        local slot, idx = getActiveSlot()
        if not slot then
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Chưa có combo nào để xóa!", 2)
            return
        end
        local removedName = tostring(slot.Name)
        table.remove(cfg.Slots, idx)
        if #cfg.Slots == 0 then
            cfg.ActiveSlot = 0
        else
            cfg.ActiveSlot = math.clamp(idx, 1, #cfg.Slots)
        end
        saveCfg()
        switchToSlot(cfg.ActiveSlot, true)
        Components.Notify(Library, Core, "Tạo Combo Riêng", "Đã xóa combo: " .. removedName, 2)
    end)

    -- 1.5. Chia Sẻ & Nhập Combo Bằng Mã (Offline ZEN1-)
    if ComboShare then
        Components.Section(tab, Core, "Chia Sẻ Combo (Share / Import)")
        shareStatusCard = Components.Paragraph(tab, Core, "MÃ CHIA SẺ & NHẬP COMBO", "Nhấn Share Combo để tạo mã, hoặc dán mã ZEN1-... rồi bấm Confirm Import.")

        local lastGeneratedCode = ""
        local importCodeText = ""
        local shareCodeInput = nil

        local function setShareInputText(val)
            if shareCodeInput and type(shareCodeInput.Set) == "function" then
                pcall(function()
                    shareCodeInput:Set(tostring(val or ""), true)
                end)
            end
        end

        Components.DualButtons(tab, Core, {
            Text = "Share Combo",
            Desc = "Tạo mã chia sẻ cho Slot đang chọn",
            Callback = function()
                local slot, idx = getActiveSlot()
                if not slot then
                    Components.Notify(Library, Core, "Share Combo", "Chưa có combo nào để chia sẻ! Nhấn '+ Thêm Slot Combo' trước.", 3)
                    return
                end
                local okEnc, codeOrErr = ComboShare.Encode(slot)
                if not okEnc then
                    Components.UpdateParagraph(shareStatusCard, Core, "Không thể tạo mã", tostring(codeOrErr))
                    Components.Notify(Library, Core, "Share Combo", tostring(codeOrErr), 3)
                    return
                end
                lastGeneratedCode = codeOrErr
                importCodeText = codeOrErr
                pendingImportSlot = nil
                setShareInputText(codeOrErr)

                local copied = ComboShare.TryCopyClipboard(codeOrErr)
                Components.UpdateParagraph(
                    shareStatusCard,
                    Core,
                    string.format("Đã tạo mã Slot %d (%s)", idx, tostring(slot.Name)),
                    codeOrErr
                )
                Components.Notify(
                    Library,
                    Core,
                    "Share Combo",
                    copied and "Đã tạo mã và sao chép vào clipboard!" or "Đã tạo mã! Copy thủ công từ ô mã bên dưới.",
                    3
                )
            end,
        }, {
            Text = "Copy Code",
            Desc = "Sao chép mã chia sẻ hiện tại",
            Callback = function()
                local targetCode = (#lastGeneratedCode > 0) and lastGeneratedCode or importCodeText
                if #tostring(targetCode) == 0 then
                    Components.Notify(Library, Core, "Copy Code", "Chưa có mã nào để sao chép!", 2)
                    return
                end
                local copied = ComboShare.TryCopyClipboard(targetCode)
                Components.Notify(
                    Library,
                    Core,
                    "Copy Code",
                    copied and "Đã sao chép mã vào clipboard!" or "Executor không hỗ trợ clipboard, hãy copy thủ công từ ô mã.",
                    3
                )
            end,
        })

        Components.Button(tab, Core, "Paste Code", "Lấy nhanh mã chia sẻ từ clipboard (nếu hỗ trợ)", function()
            local okPaste, clipText = ComboShare.TryPasteClipboard()
            if not okPaste or #tostring(clipText) == 0 then
                Components.Notify(Library, Core, "Paste Code", "Không đọc được clipboard, hãy dán thủ công vào ô Import By Code.", 3)
                return
            end
            importCodeText = clipText
            pendingImportSlot = nil
            setShareInputText(clipText)
            Components.Notify(Library, Core, "Paste Code", "Đã dán mã từ clipboard! Nhấn Confirm Import để chọn Slot lưu.", 2)
        end)

        shareCodeInput = Components.Input(tab, Core, "Import By Code", "Dán hoặc nhập mã chia sẻ (ZEN1-...)", "ZEN1-...", "", function(val)
            importCodeText = tostring(val or "")
            pendingImportSlot = nil
        end)

        local activeSlotPickerGui = nil

        local function closeSlotPicker()
            if activeSlotPickerGui and activeSlotPickerGui.Parent then
                pcall(function()
                    activeSlotPickerGui:Destroy()
                end)
            end
            activeSlotPickerGui = nil
        end

        Core.OnCleanup(closeSlotPicker)

        local function openSlotPickerModal(toApply)
            closeSlotPicker()
            local parentGui = resolveModalParent()
            if not parentGui then
                return
            end
            local prev = parentGui:FindFirstChild("ZenComboImportSlotPicker")
            if prev then
                prev:Destroy()
            end

            local pickerGui = Instance.new("ScreenGui")
            pickerGui.Name = "ZenComboImportSlotPicker"
            pickerGui.ResetOnSpawn = false
            pickerGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
            pickerGui.DisplayOrder = 140
            pickerGui.Parent = parentGui
            Core.TrackInstance(pickerGui)
            activeSlotPickerGui = pickerGui

            local backdrop = Instance.new("TextButton")
            backdrop.Name = "Backdrop"
            backdrop.Size = UDim2.fromScale(1, 1)
            backdrop.BackgroundColor3 = Color3.new(0, 0, 0)
            backdrop.BackgroundTransparency = 0.45
            backdrop.BorderSizePixel = 0
            backdrop.AutoButtonColor = false
            backdrop.Text = ""
            backdrop.Parent = pickerGui

            local cam = workspace.CurrentCamera
            local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
            local modalW = math.min(360, math.max(280, math.floor(vp.X - 32)))
            local modalH = 336

            local card = Instance.new("Frame")
            card.Name = "SlotPickerCard"
            card.AnchorPoint = Vector2.new(0.5, 0.5)
            card.Position = UDim2.fromScale(0.5, 0.5)
            card.Size = UDim2.fromOffset(modalW, modalH)
            card.BackgroundColor3 = Color3.fromHex("#0D0A16")
            card.BackgroundTransparency = 0.08
            card.BorderSizePixel = 0
            card.Parent = pickerGui

            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 14)
            corner.Parent = card

            local stroke = Instance.new("UIStroke")
            stroke.Color = Color3.fromHex("#A855F7")
            stroke.Thickness = 1.3
            stroke.Transparency = 0.2
            stroke.Parent = card

            local pad = Instance.new("UIPadding")
            pad.PaddingTop = UDim.new(0, 14)
            pad.PaddingBottom = UDim.new(0, 12)
            pad.PaddingLeft = UDim.new(0, 14)
            pad.PaddingRight = UDim.new(0, 14)
            pad.Parent = card

            local layout = Instance.new("UIListLayout")
            layout.SortOrder = Enum.SortOrder.LayoutOrder
            layout.Padding = UDim.new(0, 7)
            layout.Parent = card

            local titleLbl = Instance.new("TextLabel")
            titleLbl.LayoutOrder = 1
            titleLbl.Size = UDim2.new(1, 0, 0, 20)
            titleLbl.BackgroundTransparency = 1
            titleLbl.Font = Enum.Font.GothamBold
            titleLbl.Text = "Chọn Combo Slot Muốn Nhập"
            titleLbl.TextColor3 = Color3.fromHex("#F5F3FF")
            titleLbl.TextSize = 14
            titleLbl.TextXAlignment = Enum.TextXAlignment.Left
            titleLbl.Parent = card

            local subLbl = Instance.new("TextLabel")
            subLbl.LayoutOrder = 2
            subLbl.Size = UDim2.new(1, 0, 0, 16)
            subLbl.BackgroundTransparency = 1
            subLbl.Font = Enum.Font.GothamMedium
            subLbl.Text = string.format("Combo sắp nhập: %s (%d bước)", tostring(toApply.Name), #(toApply.Blocks or {}))
            subLbl.TextColor3 = Color3.fromHex("#C4B5FD")
            subLbl.TextSize = 11
            subLbl.TextTruncate = Enum.TextTruncate.AtEnd
            subLbl.TextXAlignment = Enum.TextXAlignment.Left
            subLbl.Parent = card

            local picked = false
            local function pickSlot(targetIdx, isNewSlot)
                if picked then
                    return
                end
                picked = true
                closeSlotPicker()
                local destIdx = isNewSlot and (#cfg.Slots + 1) or targetIdx
                cfg.Slots[destIdx] = normalizeSlot(toApply, destIdx)
                pendingImportSlot = nil
                saveCfg()
                switchToSlot(destIdx)
                Components.UpdateParagraph(
                    shareStatusCard,
                    Core,
                    string.format("Đã nhập vào Combo %d: %s", destIdx, tostring(cfg.Slots[destIdx].Name)),
                    "Đã lưu cấu hình và đồng bộ sang Macro Combo."
                )
                Components.Notify(Library, Core, "Confirm Import", string.format("Đã nhập combo '%s' vào Combo %d!", tostring(cfg.Slots[destIdx].Name), destIdx), 3)
            end

            local newBtn = Instance.new("TextButton")
            newBtn.LayoutOrder = 3
            newBtn.Size = UDim2.new(1, 0, 0, 36)
            newBtn.BackgroundColor3 = Color3.fromHex("#3B1D6E")
            newBtn.BackgroundTransparency = 0.08
            newBtn.AutoButtonColor = false
            newBtn.Font = Enum.Font.GothamBold
            newBtn.Text = "  + Tạo Slot Mới Để Nhập"
            newBtn.TextColor3 = Color3.fromHex("#F5F3FF")
            newBtn.TextSize = 12
            newBtn.TextXAlignment = Enum.TextXAlignment.Left
            newBtn.Parent = card

            local nbc = Instance.new("UICorner")
            nbc.CornerRadius = UDim.new(0, 8)
            nbc.Parent = newBtn

            local nbs = Instance.new("UIStroke")
            nbs.Color = Color3.fromHex("#A855F7")
            nbs.Thickness = 1.2
            nbs.Parent = newBtn

            newBtn.MouseButton1Click:Connect(function()
                pickSlot(nil, true)
            end)
            newBtn.Activated:Connect(function()
                pickSlot(nil, true)
            end)

            local scroll = Instance.new("ScrollingFrame")
            scroll.LayoutOrder = 4
            scroll.Size = UDim2.new(1, 0, 0, 176)
            scroll.BackgroundTransparency = 1
            scroll.BorderSizePixel = 0
            scroll.ScrollBarThickness = 4
            scroll.ScrollBarImageColor3 = Color3.fromHex("#A855F7")
            scroll.CanvasSize = UDim2.fromOffset(0, math.max(1, #cfg.Slots) * 42)
            scroll.Parent = card

            local scrollLayout = Instance.new("UIListLayout")
            scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
            scrollLayout.Padding = UDim.new(0, 6)
            scrollLayout.Parent = scroll

            if #cfg.Slots == 0 then
                local emptyLbl = Instance.new("TextLabel")
                emptyLbl.Size = UDim2.new(1, 0, 0, 36)
                emptyLbl.BackgroundTransparency = 1
                emptyLbl.Font = Enum.Font.GothamMedium
                emptyLbl.Text = "Chưa có combo nào — hãy bấm '+ Tạo Slot Mới Để Nhập'."
                emptyLbl.TextColor3 = Color3.fromHex("#9E95B8")
                emptyLbl.TextSize = 11
                emptyLbl.TextWrapped = true
                emptyLbl.Parent = scroll
            else
                for sIdx = 1, #cfg.Slots do
                    local existing = cfg.Slots[sIdx]
                    local curName = existing and tostring(existing.Name or ("Combo " .. sIdx)) or ("Combo " .. sIdx)
                    local curCount = (existing and type(existing.Blocks) == "table") and #existing.Blocks or 0

                    local btn = Instance.new("TextButton")
                    btn.LayoutOrder = sIdx
                    btn.Size = UDim2.new(1, -6, 0, 36)
                    btn.BackgroundColor3 = (sIdx == cfg.ActiveSlot) and Color3.fromHex("#251746") or Color3.fromHex("#151024")
                    btn.BackgroundTransparency = 0.1
                    btn.AutoButtonColor = false
                    btn.Font = Enum.Font.GothamSemibold
                    btn.Text = string.format("  Ghi đè %d: %s (%d bước)", sIdx, curName, curCount)
                    btn.TextColor3 = Color3.fromHex("#F5F3FF")
                    btn.TextSize = 11.5
                    btn.TextTruncate = Enum.TextTruncate.AtEnd
                    btn.TextXAlignment = Enum.TextXAlignment.Left
                    btn.Parent = scroll

                    local bc = Instance.new("UICorner")
                    bc.CornerRadius = UDim.new(0, 8)
                    bc.Parent = btn

                    local bs = Instance.new("UIStroke")
                    bs.Color = (sIdx == cfg.ActiveSlot) and Color3.fromHex("#A855F7") or Color3.fromHex("#2D234A")
                    bs.Thickness = 1
                    bs.Parent = btn

                    btn.MouseButton1Click:Connect(function()
                        pickSlot(sIdx, false)
                    end)
                    btn.Activated:Connect(function()
                        pickSlot(sIdx, false)
                    end)
                end
            end

            local cancelBtn = Instance.new("TextButton")
            cancelBtn.LayoutOrder = 10
            cancelBtn.Size = UDim2.new(1, 0, 0, 32)
            cancelBtn.BackgroundColor3 = Color3.fromHex("#2B121B")
            cancelBtn.BackgroundTransparency = 0.15
            cancelBtn.AutoButtonColor = false
            cancelBtn.Font = Enum.Font.GothamBold
            cancelBtn.Text = "Hủy Bỏ"
            cancelBtn.TextColor3 = Color3.fromHex("#FCA5A5")
            cancelBtn.TextSize = 11.5
            cancelBtn.Parent = card

            local cc = Instance.new("UICorner")
            cc.CornerRadius = UDim.new(0, 8)
            cc.Parent = cancelBtn

            local cs = Instance.new("UIStroke")
            cs.Color = Color3.fromHex("#7F1D1D")
            cs.Thickness = 1
            cs.Parent = cancelBtn

            cancelBtn.MouseButton1Click:Connect(closeSlotPicker)
            cancelBtn.Activated:Connect(closeSlotPicker)
            backdrop.MouseButton1Click:Connect(closeSlotPicker)
        end

        Components.Button(tab, Core, "Confirm Import", "Tạo slot mới hoặc ghi đè slot có sẵn để nhập combo", function()
            local toApply = pendingImportSlot
            if not toApply then
                local okDec, decodedOrErr = ComboShare.Decode(importCodeText)
                if not okDec then
                    Components.UpdateParagraph(shareStatusCard, Core, "Không thể Import", tostring(decodedOrErr))
                    Components.Notify(Library, Core, "Confirm Import", tostring(decodedOrErr), 3)
                    return
                end
                toApply = normalizeSlot(decodedOrErr, math.max(1, cfg.ActiveSlot))
            end
            openSlotPickerModal(toApply)
        end)
    end

    -- 2. Hành Động Phụ (theo từng slot)
    Components.Section(tab, Core, "Hành Động Phụ (Theo Slot)")

    soruAimToggle = Components.Toggle(tab, Core, "SORU AIM", "Bật để hiện nút [Soru] trên từng block và kích hoạt Soru Aim sau chiêu", initialSlot ~= nil and initialSlot.ExtraActions.SoruAim == true, function(val)
        local slot = getActiveSlot()
        if not slot then
            if val == true and soruAimToggle and type(soruAimToggle.Set) == "function" then
                soruAimToggle:Set(false, true)
            end
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Hãy nhấn '+ Thêm Slot Combo' để tạo combo trước!", 2)
            return
        end
        slot.ExtraActions.SoruAim = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    raceV3Toggle = Components.Toggle(tab, Core, "RACE V3", "Bật để hiện nút [V3] trên từng block và kích hoạt Race V3 (T) sau chiêu", initialSlot ~= nil and initialSlot.ExtraActions.RaceV3 == true, function(val)
        local slot = getActiveSlot()
        if not slot then
            if val == true and raceV3Toggle and type(raceV3Toggle.Set) == "function" then
                raceV3Toggle:Set(false, true)
            end
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Hãy nhấn '+ Thêm Slot Combo' để tạo combo trước!", 2)
            return
        end
        slot.ExtraActions.RaceV3 = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    blockM1Toggle = Components.Toggle(tab, Core, "M1", "Bật để hiện nút [M1] trên từng block và đánh thường M1 sau chiêu", initialSlot ~= nil and initialSlot.ExtraActions.BlockM1 == true, function(val)
        local slot = getActiveSlot()
        if not slot then
            if val == true and blockM1Toggle and type(blockM1Toggle.Set) == "function" then
                blockM1Toggle:Set(false, true)
            end
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Hãy nhấn '+ Thêm Slot Combo' để tạo combo trước!", 2)
            return
        end
        slot.ExtraActions.BlockM1 = val == true
        saveCfg()
        refreshSlotStatusCard()
        refreshAllExtraRows()
        syncToAutoCombo(false)
    end)

    -- 3. Điều khiển Khối Chiêu & Áp Dụng
    Components.Section(tab, Core, "Khối Chiêu (Skill Blocks)")

    Components.Button(tab, Core, "+ Thêm Khối Chiêu", "Thêm một khối chiêu mới vào slot hiện tại", function()
        local slot = getActiveSlot()
        if not slot then
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Chưa có combo nào! Hãy nhấn '+ Thêm Slot Combo' trước.", 3)
            return
        end
        table.insert(slot.Blocks, createDefaultBlock())
        saveCfg()
        buildBlockCard(#slot.Blocks)
        refreshSlotStatusCard()
    end)

    Components.Button(tab, Core, "Xóa Tất Cả", "Xóa toàn bộ khối chiêu trong slot hiện tại", function()
        local slot = getActiveSlot()
        if not slot then
            Components.Notify(Library, Core, "Tạo Combo Riêng", "Chưa có combo nào!", 2)
            return
        end
        table.clear(slot.Blocks)
        saveCfg()
        clearDynamicCards()
        refreshSlotStatusCard()
    end)

    Components.Button(tab, Core, "Áp Dụng Vào Combo", "Đồng bộ chuỗi chiêu, độ trễ và dữ liệu phụ sang Macro Combo", function()
        syncToAutoCombo(true)
    end)

    Components.Divider(tab, Core)

    rebuildAllBlocks()
    syncToAutoCombo(false)
    Core.SetModuleStatus("CustomComboBuilder", true, "Đã nạp v6 (Dynamic Combo Builder)")
end

return CustomComboBuilder
end)

-- ======================================================================
-- MODULE: AutoMovement
-- ======================================================================
__define("AutoMovement", function()
--[[
    ZEN HUB - AutoMovement.lua
    Trách nhiệm: Tăng tốc độ chạy (Speed Boost) và Nhảy vô hạn (Infinite Jump).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AutoMovement = {}

local CONFIG_PATH = "ZenHub/automovement_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    SpeedBoostEnabled = false,
    WalkSpeed = 60,
    InfiniteJumpEnabled = false,
}

function AutoMovement.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local function restoreWalkSpeed()
        local char = localPlr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Parent then
            pcall(function()
                hum.WalkSpeed = 16
            end)
        end
    end

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI DI CHUYỂN", "")

    local function refreshUI()
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format(
                "Tăng Tốc: %s  |  Nhảy Vô Hạn: %s",
                cfg.SpeedBoostEnabled and "BẬT" or "TẮT",
                cfg.InfiniteJumpEnabled and "BẬT" or "TẮT"
            ),
            string.format(
                "Tốc Độ Chạy: %d\nNhảy Vô Hạn: %s",
                cfg.WalkSpeed,
                cfg.InfiniteJumpEnabled and "Đang hoạt động" or "Đang tắt"
            )
        )
    end

    Components.Toggle(tab, Core, "Bật Tăng Tốc Độ Chạy", "Tăng tốc độ di chuyển của nhân vật", cfg.SpeedBoostEnabled, function(v)
        cfg.SpeedBoostEnabled = v
        if not v then
            restoreWalkSpeed()
        end
        saveCfg()
        refreshUI()
    end)

    Components.Slider(tab, Core, "Tốc Độ Chạy", "Điều chỉnh tốc độ chạy (mặc định của game là 16)", 16, 250, cfg.WalkSpeed, 2, function(v)
        cfg.WalkSpeed = v
        saveCfg()
        refreshUI()
    end)

    Components.Toggle(tab, Core, "Bật Nhảy Vô Hạn", "Cho phép nhảy liên tục trên không trung không giới hạn", cfg.InfiniteJumpEnabled, function(v)
        cfg.InfiniteJumpEnabled = v
        saveCfg()
        refreshUI()
    end)

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed or not cfg.SpeedBoostEnabled then
            return
        end

        local char = localPlr.Character
        if not char or not char.Parent then
            return
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return
        end

        local targetSpeed = math.clamp(tonumber(cfg.WalkSpeed) or 60, 16, 250)
        if hum.WalkSpeed ~= targetSpeed then
            pcall(function()
                hum.WalkSpeed = targetSpeed
            end)
        end

        local root = char:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") and hum.MoveDirection.Magnitude > 0.05 then
            local curVel = root.AssemblyLinearVelocity
            local horizSpeed = Vector3.new(curVel.X, 0, curVel.Z).Magnitude
            if horizSpeed < (targetSpeed * 0.85) then
                local moveDir = Vector3.new(hum.MoveDirection.X, 0, hum.MoveDirection.Z)
                if moveDir.Magnitude > 0.05 then
                    local unitDir = moveDir.Unit
                    pcall(function()
                        root.AssemblyLinearVelocity = Vector3.new(
                            unitDir.X * targetSpeed,
                            curVel.Y,
                            unitDir.Z * targetSpeed
                        )
                    end)
                end
            end
        end
    end)

    Core.Connect(UserInputService.JumpRequest, function()
        if Core.State.Disposed or not cfg.InfiniteJumpEnabled or UserInputService:GetFocusedTextBox() then
            return
        end
        local char = localPlr.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Parent and hum.Health > 0 then
            pcall(function()
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end)
        end
    end)

    Core.OnCleanup(function()
        restoreWalkSpeed()
    end)

    refreshUI()
    Core.SetModuleStatus("AutoMovement", true, "Đã tải v2 (Tốc Độ & Nhảy Vô Hạn)")
end

return AutoMovement
end)

-- ======================================================================
-- MODULE: EnemyESP
-- ======================================================================
__define("EnemyESP", function()
--[[
    ZEN HUB - EnemyESP.lua
    Trách nhiệm: Định vị người chơi đối địch (ESP / Map Locator) hiển thị Tên, Khoảng cách, Bounty và trạng thái Ken (Haki Quan Sát).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local EnemyESP = {}

local CONFIG_PATH = "ZenHub/enemy_esp_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 1,
    Enabled = false,
    WholeMap = false,
    MaxDistance = 800,
    IgnoreTeammates = true,
    ShowHighlight = true,
    ShowTracer = false,
}

local function isValidCharacter(model)
    if not model or not model.Parent then
        return false, nil, nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    local root = model:FindFirstChild("HumanoidRootPart")
    if not hum or not root or not root:IsA("BasePart") then
        return false, nil, nil
    end
    if hum.Health <= 0 then
        return false, nil, nil
    end
    return true, hum, root
end

local function isTeammate(localPlr, targetPlr)
    if not localPlr or not targetPlr then
        return false
    end
    local okAlly, isAlly = pcall(function()
        return localPlr:HasTag("Ally" .. targetPlr.Name) and targetPlr:HasTag("Ally" .. localPlr.Name)
    end)
    if okAlly and isAlly then
        return true
    end
    local t1 = localPlr.Team and localPlr.Team.Name or nil
    local t2 = targetPlr.Team and targetPlr.Team.Name or nil
    if t1 == "Pirates" or t1 == "Marines" or t2 == "Pirates" or t2 == "Marines" then
        return (t1 == "Marines" and t2 == "Marines")
    end
    if localPlr.Neutral or targetPlr.Neutral then
        return false
    end
    if localPlr.Team ~= nil and targetPlr.Team ~= nil and localPlr.Team == targetPlr.Team then
        return true
    end
    if localPlr.TeamColor ~= nil and targetPlr.TeamColor ~= nil and localPlr.TeamColor == targetPlr.TeamColor then
        return true
    end
    return false
end

local function formatBounty(val)
    local num = tonumber(val)
    if not num then
        return "?"
    end
    if num >= 1000000 then
        return string.format("%.1fM", num / 1000000)
    elseif num >= 1000 then
        return string.format("%.0fK", num / 1000)
    end
    return tostring(math.floor(num))
end

local function readPlayerBounty(plr)
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        local stat = ls:FindFirstChild("Bounty/Honor")
            or ls:FindFirstChild("Bounty")
            or ls:FindFirstChild("Honor")
        if stat and stat:IsA("ValueBase") then
            return formatBounty(stat.Value)
        end
    end
    local attr = plr:GetAttribute("Bounty") or plr:GetAttribute("Honor")
    if attr ~= nil then
        return formatBounty(attr)
    end
    return "?"
end

local function readPlayerLevel(plr)
    local data = plr:FindFirstChild("Data")
    if data then
        local lvl = data:FindFirstChild("Level")
        if lvl and lvl:IsA("ValueBase") and tonumber(lvl.Value) then
            return tostring(math.floor(tonumber(lvl.Value)))
        end
    end
    local ls = plr:FindFirstChild("leaderstats")
    if ls then
        local lvl = ls:FindFirstChild("Level")
        if lvl and lvl:IsA("ValueBase") and tonumber(lvl.Value) then
            return tostring(math.floor(tonumber(lvl.Value)))
        end
    end
    local attr = plr:GetAttribute("Level")
    if tonumber(attr) then
        return tostring(math.floor(tonumber(attr)))
    end
    return "?"
end

local function readKenStatus(plr, char)
    local kenOn = (plr:GetAttribute("KenActive") == true)
        or (char and char:GetAttribute("KenActive") == true)
        or (plr:GetAttribute("ObservationActive") == true)
        or (char and char:GetAttribute("ObservationActive") == true)
        or (char and char:FindFirstChild("Ken") ~= nil)

    local dodges = plr:GetAttribute("KenDodgesLeft")
        or (char and char:GetAttribute("KenDodgesLeft"))
        or plr:GetAttribute("DodgesLeft")
        or (char and char:GetAttribute("DodgesLeft"))

    local maxDodges = tonumber(
        plr:GetAttribute("KenMaxDodges")
        or (char and char:GetAttribute("KenMaxDodges"))
    ) or 9

    local kenText = kenOn and "KEN ON" or "KEN OFF"
    if dodges ~= nil and tonumber(dodges) ~= nil then
        return kenOn, string.format("%s • %d/%d", kenText, math.max(0, math.floor(tonumber(dodges))), maxDodges)
    end
    return kenOn, string.format("%s • ?/%d", kenText, maxDodges)
end

function EnemyESP.Build(tab, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local localPlr = Players.LocalPlayer

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(saved) do
            if cfg[k] ~= nil and type(v) == type(cfg[k]) then
                cfg[k] = v
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local hasDrawing = (type(Drawing) == "table" and type(Drawing.new) == "function")
    local tracked = {} -- [Player] = { Character, Root, Billboard, NameLabel, InfoLabel, Highlight, Tracer }
    local activeCount = 0
    local uiDirty = true

    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI ĐỊNH VỊ ĐỊCH (ESP)", "")

    local function refreshUI()
        local modeText = cfg.WholeMap and "Toàn Map" or string.format("%d studs", cfg.MaxDistance)
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format("TRẠNG THÁI ESP: %s (F4)", cfg.Enabled and "BẬT" or "TẮT"),
            string.format(
                "Đang theo dõi: %d đối thủ\nPhạm vi: %s  |  Highlight: %s  |  Tracer: %s",
                activeCount,
                modeText,
                cfg.ShowHighlight and "BẬT" or "TẮT",
                cfg.ShowTracer and "BẬT" or "TẮT"
            )
        )
    end

    local function destroyEntry(plr)
        local entry = tracked[plr]
        if not entry then
            return
        end
        tracked[plr] = nil
        if entry.Billboard then
            pcall(function() entry.Billboard:Destroy() end)
        end
        if entry.Highlight then
            pcall(function() entry.Highlight:Destroy() end)
        end
        if entry.Tracer then
            pcall(function() entry.Tracer:Remove() end)
        end
    end

    local function clearAll()
        local list = {}
        for plr in pairs(tracked) do
            table.insert(list, plr)
        end
        for _, plr in ipairs(list) do
            destroyEntry(plr)
        end
        if activeCount ~= 0 then
            activeCount = 0
            uiDirty = true
        end
    end

    local function createBillboard(adornee)
        local bb = Instance.new("BillboardGui")
        bb.Name = "ZEN_EnemyESP_Tag"
        bb.AlwaysOnTop = true
        bb.MaxDistance = math.huge
        bb.Size = UDim2.fromOffset(170, 40)
        bb.StudsOffset = Vector3.new(0, 3.2, 0)
        bb.Adornee = adornee
        bb.Parent = adornee
        Core.TrackInstance(bb)

        local container = Instance.new("Frame")
        container.Name = "Container"
        container.Size = UDim2.fromScale(1, 1)
        container.BackgroundTransparency = 1
        container.BorderSizePixel = 0
        container.Parent = bb

        local nameLbl = Instance.new("TextLabel")
        nameLbl.Name = "NameLabel"
        nameLbl.Size = UDim2.new(1, 0, 0, 14)
        nameLbl.Position = UDim2.fromOffset(0, 0)
        nameLbl.BackgroundTransparency = 1
        nameLbl.Font = Enum.Font.GothamBold
        nameLbl.TextScaled = false
        nameLbl.TextSize = 11
        nameLbl.TextColor3 = Color3.fromRGB(245, 243, 255)
        nameLbl.TextStrokeTransparency = 0.15
        nameLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
        nameLbl.Text = ""
        nameLbl.Parent = container

        local bountyLbl = Instance.new("TextLabel")
        bountyLbl.Name = "BountyLabel"
        bountyLbl.Size = UDim2.new(1, 0, 0, 12)
        bountyLbl.Position = UDim2.fromOffset(0, 14)
        bountyLbl.BackgroundTransparency = 1
        bountyLbl.Font = Enum.Font.GothamSemibold
        bountyLbl.TextScaled = false
        bountyLbl.TextSize = 10
        bountyLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
        bountyLbl.TextStrokeTransparency = 0.15
        bountyLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        bountyLbl.TextTruncate = Enum.TextTruncate.AtEnd
        bountyLbl.Text = ""
        bountyLbl.Parent = container

        local kenLbl = Instance.new("TextLabel")
        kenLbl.Name = "KenLabel"
        kenLbl.Size = UDim2.new(1, 0, 0, 12)
        kenLbl.Position = UDim2.fromOffset(0, 26)
        kenLbl.BackgroundTransparency = 1
        kenLbl.Font = Enum.Font.GothamSemibold
        kenLbl.TextScaled = false
        kenLbl.TextSize = 10
        kenLbl.TextColor3 = Color3.fromRGB(0, 229, 255)
        kenLbl.TextStrokeTransparency = 0.15
        kenLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        kenLbl.TextTruncate = Enum.TextTruncate.AtEnd
        kenLbl.Text = ""
        kenLbl.Parent = container

        return bb, nameLbl, bountyLbl, kenLbl
    end

    local function createHighlight(char)
        local hl = Instance.new("Highlight")
        hl.Name = "ZEN_EnemyESP_Highlight"
        hl.Adornee = char
        hl.FillColor = Color3.fromRGB(168, 85, 247)
        hl.OutlineColor = Color3.fromRGB(0, 229, 255)
        hl.FillTransparency = 0.72
        hl.OutlineTransparency = 0.15
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = char
        Core.TrackInstance(hl)
        return hl
    end

    local function createTracer()
        if not hasDrawing then
            return nil
        end
        local ok, line = pcall(Drawing.new, "Line")
        if ok and line then
            line.Color = Color3.fromRGB(0, 229, 255)
            line.Thickness = 1.4
            line.Transparency = 0.8
            line.Visible = false
            return line
        end
        return nil
    end

    -- UI Controls
    local enableToggle = Components.Toggle(tab, Core, "Bật Định Vị Địch (ESP)", "Bật/tắt định vị người chơi đối địch trên bản đồ (phím tắt F4)", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            clearAll()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Định Vị Toàn Map", "Hiển thị tất cả đối thủ trên toàn bản đồ, bỏ qua giới hạn khoảng cách", cfg.WholeMap, function(v)
        cfg.WholeMap = v
        saveCfg()
        uiDirty = true
    end)

    Components.Slider(tab, Core, "Khoảng Cách Định Vị (studs)", "Khoảng cách tối đa hiển thị ESP khi tắt Định Vị Toàn Map", 100, 5000, cfg.MaxDistance, 50, function(v)
        cfg.MaxDistance = v
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Bỏ Qua Đồng Đội", "Không hiển thị ESP đối với đồng đội / đồng minh", cfg.IgnoreTeammates, function(v)
        cfg.IgnoreTeammates = v
        saveCfg()
    end)

    Components.Toggle(tab, Core, "Hiện Khung Highlight", "Tô sáng viền và thân nhân vật đối thủ xuyên tường", cfg.ShowHighlight, function(v)
        cfg.ShowHighlight = v
        if not v then
            for _, entry in pairs(tracked) do
                if entry.Highlight then
                    pcall(function() entry.Highlight:Destroy() end)
                    entry.Highlight = nil
                end
            end
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Hiện Đường Kẻ (Tracer)", "Vẽ đường kẻ từ màn hình tới vị trí đối thủ", cfg.ShowTracer, function(v)
        cfg.ShowTracer = v
        if not v then
            for _, entry in pairs(tracked) do
                if entry.Tracer then
                    pcall(function() entry.Tracer:Remove() end)
                    entry.Tracer = nil
                end
            end
        end
        saveCfg()
        uiDirty = true
    end)

    -- Hotkey F4
    Core.Connect(UserInputService.InputBegan, function(input)
        if Core.State.Disposed or UserInputService:GetFocusedTextBox() then
            return
        end
        if input.KeyCode == Enum.KeyCode.F4 then
            cfg.Enabled = not cfg.Enabled
            if enableToggle and type(enableToggle.Set) == "function" then
                pcall(function() enableToggle:Set(cfg.Enabled) end)
            end
            if not cfg.Enabled then
                clearAll()
            end
            saveCfg()
            uiDirty = true
        end
    end)

    Core.Connect(Players.PlayerRemoving, function(plr)
        destroyEntry(plr)
    end)

    local lastScanAt = 0
    local lastUiAt = 0

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed then
            return
        end

        local now = os.clock()
        if not cfg.Enabled then
            if next(tracked) ~= nil then
                clearAll()
            end
            if uiDirty and (now - lastUiAt) >= 0.25 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        if (now - lastScanAt) >= 0.15 then
            lastScanAt = now

            local _, _, localRoot = isValidCharacter(localPlr.Character)
            local validPlayers = {}
            local count = 0

            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= localPlr then
                    local skipTeam = cfg.IgnoreTeammates and isTeammate(localPlr, plr)
                    if not skipTeam then
                        local char = plr.Character
                        local alive, _, root = isValidCharacter(char)
                        if alive and root then
                            local dist = localRoot and (localRoot.Position - root.Position).Magnitude or 0
                            local inRange = cfg.WholeMap or (not localRoot) or (dist <= cfg.MaxDistance)
                            if inRange then
                                validPlayers[plr] = true
                                count += 1

                                local entry = tracked[plr]
                                if entry and entry.Character ~= char then
                                    destroyEntry(plr)
                                    entry = nil
                                end

                                if not entry then
                                    local adornee = char:FindFirstChild("Head") or root
                                    if not adornee or not adornee:IsA("BasePart") then
                                        adornee = root
                                    end
                                    local bb, nameLbl, bountyLbl, kenLbl = createBillboard(adornee)
                                    entry = {
                                        Character = char,
                                        Root = root,
                                        Billboard = bb,
                                        NameLabel = nameLbl,
                                        BountyLabel = bountyLbl,
                                        KenLabel = kenLbl,
                                        Highlight = cfg.ShowHighlight and createHighlight(char) or nil,
                                        Tracer = cfg.ShowTracer and createTracer() or nil,
                                    }
                                    tracked[plr] = entry
                                end

                                if cfg.ShowHighlight and (not entry.Highlight or not entry.Highlight.Parent) then
                                    entry.Highlight = createHighlight(char)
                                elseif not cfg.ShowHighlight and entry.Highlight then
                                    pcall(function() entry.Highlight:Destroy() end)
                                    entry.Highlight = nil
                                end

                                if cfg.ShowTracer and not entry.Tracer then
                                    entry.Tracer = createTracer()
                                elseif not cfg.ShowTracer and entry.Tracer then
                                    pcall(function() entry.Tracer:Remove() end)
                                    entry.Tracer = nil
                                end

                                local levelStr = readPlayerLevel(plr)
                                local bountyText = readPlayerBounty(plr)
                                local kenOn, kenText = readKenStatus(plr, char)

                                entry.NameLabel.Text = string.format("%s - %dm - Lv %s", plr.Name, math.floor(dist), levelStr)
                                entry.BountyLabel.Text = bountyText
                                entry.KenLabel.Text = kenText
                                entry.KenLabel.TextColor3 = kenOn
                                    and Color3.fromRGB(250, 204, 21)
                                    or Color3.fromRGB(0, 229, 255)
                            end
                        end
                    end
                end
            end

            local toRemove = {}
            for plr in pairs(tracked) do
                if not validPlayers[plr] then
                    table.insert(toRemove, plr)
                end
            end
            for _, plr in ipairs(toRemove) do
                destroyEntry(plr)
            end

            if count ~= activeCount then
                activeCount = count
                uiDirty = true
            end
        end

        if uiDirty and (now - lastUiAt) >= 0.25 then
            uiDirty = false
            lastUiAt = now
            refreshUI()
        end
    end)

    Core.Connect(RunService.RenderStepped, function()
        if Core.State.Disposed or not cfg.Enabled or not cfg.ShowTracer then
            return
        end
        local cam = Workspace.CurrentCamera
        if not cam then
            return
        end
        local vpSize = cam.ViewportSize
        local fromPos = Vector2.new(vpSize.X * 0.5, vpSize.Y * 0.92)

        for _, entry in pairs(tracked) do
            local line = entry.Tracer
            local root = entry.Root
            if line and root and root.Parent then
                local vp, onScreen = cam:WorldToViewportPoint(root.Position)
                if onScreen and vp.Z > 0 then
                    line.From = fromPos
                    line.To = Vector2.new(vp.X, vp.Y)
                    line.Visible = true
                else
                    line.Visible = false
                end
            elseif line then
                line.Visible = false
            end
        end
    end)

    Core.OnCleanup(function()
        clearAll()
    end)

    refreshUI()
    Core.SetModuleStatus("EnemyESP", true, "Đã tải v1 (ESP + Bounty + Ken)")
end

return EnemyESP
end)

-- ======================================================================
-- MODULE: FruitESP
-- ======================================================================
__define("FruitESP", function()
--[[
    ZEN HUB - FruitESP.lua
    Trách nhiệm: Định vị Trái Ác Quỷ (ESP Fruit) mặc định toàn bản đồ, hiển thị tên trái, khoảng cách và thông báo khi có trái.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FruitESP = {}

local CONFIG_PATH = "ZenHub/fruit_esp_cfg.json"

local DEFAULT_CFG = {
    ConfigVersion = 2,
    Enabled = false,
    NotifyOnSpawn = true,
}

local function getFruitPart(obj)
    if not obj or not obj.Parent then
        return nil
    end
    local handle = obj:FindFirstChild("Handle")
    if handle and handle:IsA("BasePart") then
        return handle
    end
    if obj:IsA("Model") then
        if obj.PrimaryPart and obj.PrimaryPart:IsA("BasePart") then
            return obj.PrimaryPart
        end
        return obj:FindFirstChildWhichIsA("BasePart")
    end
    return obj:FindFirstChildWhichIsA("BasePart")
end

local function isPlayerOwnedObject(obj)
    local cur = obj and obj.Parent
    while cur and cur ~= Workspace do
        if cur:IsA("Backpack") or cur:IsA("Player") then
            return true
        end
        if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then
            return true
        end
        cur = cur.Parent
    end
    return false
end

local function isSpawnedFruit(obj)
    if not obj or not obj.Parent then
        return false
    end
    if not (obj:IsA("Tool") or obj:IsA("Model")) then
        return false
    end
    if isPlayerOwnedObject(obj) then
        return false
    end

    local lowerName = string.lower(obj.Name or "")
    local looksLikeFruit = string.find(lowerName, "fruit", 1, true) ~= nil
        or obj:FindFirstChild("Fruit") ~= nil
        or obj:GetAttribute("OriginalName") ~= nil
        or obj:GetAttribute("FruitName") ~= nil

    if not looksLikeFruit then
        return false
    end

    return getFruitPart(obj) ~= nil
end

local function resolveFruitName(obj)
    local attr = obj:GetAttribute("OriginalName") or obj:GetAttribute("FruitName")
    if type(attr) == "string" and #attr > 0 then
        return attr
    end
    local nameVal = obj:FindFirstChild("FruitName") or obj:FindFirstChild("OriginalName")
    if nameVal and nameVal:IsA("StringValue") and #nameVal.Value > 0 then
        return nameVal.Value
    end
    local trimmed = (obj.Name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #trimmed == 0 or string.lower(trimmed) == "fruit" then
        return "Trái Ác Quỷ"
    end
    return trimmed
end

function FruitESP.Build(tabOrProxy, ctx)
    local Core = ctx.Core
    local Components = ctx.Components
    local Library = ctx.WindUI or ctx.Library
    local localPlr = Players.LocalPlayer

    local tab = (type(tabOrProxy) == "table" and tabOrProxy._container) or tabOrProxy

    local cfg = {}
    for k, v in pairs(DEFAULT_CFG) do
        cfg[k] = v
    end
    local okLoad, saved = Core.SafeReadJson(CONFIG_PATH, nil)
    if okLoad and type(saved) == "table" and tonumber(saved.ConfigVersion) == DEFAULT_CFG.ConfigVersion then
        for k, v in pairs(DEFAULT_CFG) do
            if saved[k] ~= nil and type(saved[k]) == type(v) then
                cfg[k] = saved[k]
            end
        end
    end

    local function saveCfg()
        cfg.ConfigVersion = DEFAULT_CFG.ConfigVersion
        Core.SafeWriteJson(CONFIG_PATH, cfg)
    end

    local tracked = {}
    local notifiedFruits = {}
    local activeCount = 0
    local uiDirty = true
    local lastScanAt = 0
    local lastUiAt = 0

    Components.Section(tab, Core, "Định Vị Trái Ác Quỷ (ESP Fruit)")
    local statusCard = Components.Paragraph(tab, Core, "TRẠNG THÁI ESP FRUIT", "")

    local function refreshUI()
        Components.UpdateParagraph(
            statusCard,
            Core,
            string.format("ESP FRUIT: %s", cfg.Enabled and "BẬT" or "TẮT"),
            string.format("Đang phát hiện: %d trái  |  Phạm vi: Toàn Bản Đồ", activeCount)
        )
    end

    local function destroyEntry(fruitObj)
        local entry = tracked[fruitObj]
        if not entry then
            return
        end
        tracked[fruitObj] = nil
        if entry.Billboard then
            pcall(function() entry.Billboard:Destroy() end)
        end
    end

    local function clearAll()
        local list = {}
        for obj in pairs(tracked) do
            table.insert(list, obj)
        end
        for _, obj in ipairs(list) do
            destroyEntry(obj)
        end
        if activeCount ~= 0 then
            activeCount = 0
            uiDirty = true
        end
    end

    local function createBillboard(adornee)
        local bb = Instance.new("BillboardGui")
        bb.Name = "ZEN_FruitESP_Tag"
        bb.AlwaysOnTop = true
        bb.MaxDistance = math.huge
        bb.Size = UDim2.fromOffset(190, 34)
        bb.StudsOffset = Vector3.new(0, 2.5, 0)
        bb.Adornee = adornee
        bb.Parent = adornee
        Core.TrackInstance(bb)

        local titleLbl = Instance.new("TextLabel")
        titleLbl.Name = "FruitTitle"
        titleLbl.Size = UDim2.new(1, 0, 0, 16)
        titleLbl.Position = UDim2.fromOffset(0, 0)
        titleLbl.BackgroundTransparency = 1
        titleLbl.Font = Enum.Font.GothamBold
        titleLbl.TextSize = 12
        titleLbl.TextColor3 = Color3.fromRGB(251, 191, 36)
        titleLbl.TextStrokeTransparency = 0.15
        titleLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
        titleLbl.Text = ""
        titleLbl.Parent = bb

        local distLbl = Instance.new("TextLabel")
        distLbl.Name = "FruitDist"
        distLbl.Size = UDim2.new(1, 0, 0, 14)
        distLbl.Position = UDim2.fromOffset(0, 16)
        distLbl.BackgroundTransparency = 1
        distLbl.Font = Enum.Font.GothamSemibold
        distLbl.TextSize = 10.5
        distLbl.TextColor3 = Color3.fromRGB(196, 181, 253)
        distLbl.TextStrokeTransparency = 0.15
        distLbl.TextStrokeColor3 = Color3.new(0, 0, 0)
        distLbl.Text = ""
        distLbl.Parent = bb

        return bb, titleLbl, distLbl
    end

    Components.Toggle(tab, Core, "Bật ESP Trái Ác Quỷ", "Tự động định vị tất cả trái ác quỷ trên toàn bản đồ", cfg.Enabled, function(v)
        cfg.Enabled = v
        if not v then
            clearAll()
        end
        saveCfg()
        uiDirty = true
    end)

    Components.Toggle(tab, Core, "Thông Báo Khi Có Trái", "Gửi thông báo ngay khi phát hiện trái ác quỷ trên bản đồ", cfg.NotifyOnSpawn, function(v)
        cfg.NotifyOnSpawn = v
        saveCfg()
    end)

    local function collectSpawnedFruits()
        local found = {}
        local containers = { Workspace }
        local fruitsFolder = Workspace:FindFirstChild("Fruits")
        if fruitsFolder then
            table.insert(containers, fruitsFolder)
        end
        for _, container in ipairs(containers) do
            for _, child in ipairs(container:GetChildren()) do
                if isSpawnedFruit(child) then
                    found[child] = true
                end
            end
        end
        return found
    end

    Core.Connect(RunService.Heartbeat, function()
        if Core.State.Disposed then
            return
        end
        local now = os.clock()
        if not cfg.Enabled then
            if uiDirty and (now - lastUiAt) >= 0.25 then
                uiDirty = false
                lastUiAt = now
                refreshUI()
            end
            return
        end

        if (now - lastScanAt) >= 0.35 then
            lastScanAt = now
            local char = localPlr and localPlr.Character
            local lRoot = char and char:FindFirstChild("HumanoidRootPart")
            local cam = Workspace.CurrentCamera
            local refPos = (lRoot and lRoot:IsA("BasePart") and lRoot.Position)
                or (cam and cam.CFrame.Position)
                or Vector3.zero

            local validFruits = {}
            local count = 0
            local spawned = collectSpawnedFruits()

            for fruitObj in pairs(spawned) do
                local part = getFruitPart(fruitObj)
                if part then
                    local dist = (refPos - part.Position).Magnitude
                    validFruits[fruitObj] = true
                    count += 1
                    local fName = resolveFruitName(fruitObj)

                    if cfg.NotifyOnSpawn and not notifiedFruits[fruitObj] then
                        notifiedFruits[fruitObj] = true
                        Components.Notify(
                            Library,
                            Core,
                            "ESP Fruit",
                            string.format("Phát hiện %s cách %dm!", fName, math.floor(dist)),
                            4
                        )
                    end

                    local entry = tracked[fruitObj]
                    if not entry or entry.Part ~= part or not entry.Billboard or not entry.Billboard.Parent then
                        destroyEntry(fruitObj)
                        local bb, titleLbl, distLbl = createBillboard(part)
                        entry = {
                            Part = part,
                            Billboard = bb,
                            TitleLabel = titleLbl,
                            DistLabel = distLbl,
                        }
                        tracked[fruitObj] = entry
                    end

                    entry.TitleLabel.Text = "[FRUIT] " .. fName
                    entry.DistLabel.Text = string.format("%dm", math.floor(dist))
                end
            end

            local toRemove = {}
            for obj in pairs(tracked) do
                if not validFruits[obj] then
                    table.insert(toRemove, obj)
                end
            end
            for _, obj in ipairs(toRemove) do
                destroyEntry(obj)
            end

            for obj in pairs(notifiedFruits) do
                if not obj.Parent then
                    notifiedFruits[obj] = nil
                end
            end

            if count ~= activeCount then
                activeCount = count
                uiDirty = true
            end
        end

        if uiDirty and (now - lastUiAt) >= 0.25 then
            uiDirty = false
            lastUiAt = now
            refreshUI()
        end
    end)

    Core.OnCleanup(function()
        clearAll()
        table.clear(notifiedFruits)
    end)

    refreshUI()
    Core.SetModuleStatus("FruitESP", true, "Đã tải v2 (ESP Fruit Toàn Map)")
end

return FruitESP
end)

-- ======================================================================
-- KHỞI CHẠY
-- ======================================================================
if type(getgenv) == "function" then
    local prevCtx = getgenv().__ZEN_HUB_CTX
    if type(prevCtx) == "table" and prevCtx.Core and type(prevCtx.Core.Cleanup) == "function" then
        pcall(prevCtx.Core.Cleanup, false)
    end
end

-- ======================================================================
-- LIÊN KẾT UI: dán link raw GitHub của ZenHub_UI.lua vào UI_URL
-- (hoặc đặt getgenv().ZEN_UI_URL = "link" trước khi chạy file này).
-- Thứ tự nạp: UI đã chạy sẵn -> link HttpGet -> file trong workspace.
-- ======================================================================
local UI_URL = "https://raw.githubusercontent.com/Naknohack/hghghghghghghg/refs/heads/main/ZenHub_UI.lua"
local UI_PATH = "ZenHub/ZenHub_UI.lua"

local function loadUI()
    local genv = type(getgenv) == "function" and getgenv() or nil
    if genv and type(genv.__ZEN_UI) == "table" then
        return genv.__ZEN_UI
    end

    local url = (genv and genv.ZEN_UI_URL) or UI_URL
    if type(url) == "string" and url:match("^https?://") and not url:find("USER/REPO", 1, true) then
        local okGet, src = pcall(function()
            return game:HttpGet(url)
        end)
        if okGet and type(src) == "string" and #src > 0 then
            local chunk, err = loadstring(src, "=ZenHub_UI")
            if not chunk then
                error("Compile error in UI (URL): " .. tostring(err))
            end
            return chunk()
        end
        warn("[ZenHub] Không tải được UI từ link, thử file workspace...")
    end

    if type(isfile) == "function" and type(readfile) == "function" and isfile(UI_PATH) then
        local chunk, err = loadstring(readfile(UI_PATH), "@" .. UI_PATH)
        if not chunk then
            error("Compile error in " .. UI_PATH .. ": " .. tostring(err))
        end
        return chunk()
    end
    error("Không tìm thấy giao diện. Điền UI_URL (link raw GitHub), hoặc chạy ZenHub_UI.lua trước, hoặc lưu nó tại: " .. UI_PATH)
end

local Core = __require("Core")
Core.State.Disposed = false
Core.State.StartTime = os.clock()
Core.SetModuleStatus("Core", true, "Loaded")

local okUI, UI = Core.SafeCall("ZenHub.LoadUI", loadUI)
if not okUI or type(UI) ~= "table" then
    Core.LogError("Main", "Không thể nạp file giao diện ZenHub_UI.")
    return
end

local Theme, Library, Components = UI.Theme, UI.Library, UI.Components
Core.SetModuleStatus("Theme", true, "Loaded")
Core.SetModuleStatus("ZenUI", true, "Loaded")

local beforeSnap = Core.SnapshotGuiRoot()

Core.State.WindUI = Library
Core.State.Library = Library
UI.ApplyTheme(Core)

local ctx = {
    Core = Core,
    Theme = Theme,
    Components = Components,
    WindUI = Library,
    Library = Library,
    UI = UI,
    Window = nil,
}
if type(getgenv) == "function" then
    getgenv().__ZEN_HUB_CTX = ctx
end

Core.OnCleanup(function()
    UI.Destroy()
    Core.Cleanup(true)
end)

local function launchWithPlatform(platform)
    if Core.State.Disposed then
        return
    end
    local selectedPlatform = (platform == "Mobile") and "Mobile" or "PC"
    Core.State.Platform = selectedPlatform

    -- Nạp module chức năng song song trong lúc phát intro
    local modulesReady = false
    local ComboShare, AutoCombo, Aimbot, CooldownHUD, CustomComboBuilder, AutoMovement, EnemyESP, FruitESP
    Core.SpawnTask(function()
        local function safeLoad(modName)
            local ok, res = Core.SafeCall("LoadModule:" .. modName, __require, modName)
            if ok and res ~= nil then
                Core.SetModuleStatus(modName, true, "Loaded")
                return res
            end
            Core.SetModuleStatus(modName, false, tostring(res or "Load error"))
            return nil
        end
        Core.SetModuleStatus("Components", true, "Loaded")
        ComboShare = safeLoad("ComboShare"); ctx.ComboShare = ComboShare; task.wait()
        AutoCombo = safeLoad("AutoCombo"); task.wait()
        Aimbot = safeLoad("Aimbot"); task.wait()
        CooldownHUD = safeLoad("CooldownHUD"); task.wait()
        CustomComboBuilder = safeLoad("CustomComboBuilder"); task.wait()
        AutoMovement = safeLoad("AutoMovement"); task.wait()
        EnemyESP = safeLoad("EnemyESP"); task.wait()
        FruitESP = safeLoad("FruitESP")
        Core.SafeCall("Core.LoadConfig", Core.LoadConfig)
        modulesReady = true
    end)

    UI.PlayIntro(Core, selectedPlatform)

    local modDeadline = os.clock() + 8.0
    while not modulesReady and not Core.State.Disposed and os.clock() < modDeadline do
        task.wait(0.03)
    end
    if Core.State.Disposed or not modulesReady then
        return
    end

    local Window = UI.CreateWindow(ctx, selectedPlatform, {
        OnUnload = function() Core.Cleanup(false) end,
        BeforeSnap = beforeSnap,
    })

    local function addTab(title, icon, desc, mod, label, ...)
        local tab = Window:AddTab(title, icon, desc)
        if mod and type(mod.Build) == "function" then
            Core.SafeCall("BuildTab:" .. label, mod.Build, tab, ctx)
        end
        task.wait()
        return tab
    end

    addTab("Macro Combo", "⚡", "Hệ thống macro combo 1 phím & chọn mục tiêu chính xác", AutoCombo, "Macro Combo")
    addTab("Tự Ngắm", "🎯", "Khóa mục tiêu, dự đoán di chuyển & hỗ trợ ngắm", Aimbot, "Aimbot")
    addTab("Thanh Hồi Chiêu", "⏱", "Theo dõi thời gian hồi chiêu kỹ năng & tộc trực quan", CooldownHUD, "Cooldown HUD")
    addTab("Tạo Combo Riêng", "✦", "Trình tạo chuỗi macro tùy chỉnh không giới hạn slot", CustomComboBuilder, "Custom Combo")
    addTab("Di Chuyển", "➤", "Tự động di chuyển, né tránh & giữ khoảng cách PvP", AutoMovement, "Auto Movement")

    local espTab = Window:AddTab("Định Vị (ESP)", "eye", "Hiển thị vị trí địch, trái ác quỷ (ESP Fruit), truy nã & Ken toàn bản đồ")
    Core.SafeCall("BuildTab:Enemy ESP", EnemyESP.Build, espTab, ctx)
    if FruitESP and type(FruitESP.Build) == "function" then
        Core.SafeCall("BuildTab:Fruit ESP", FruitESP.Build, espTab, ctx)
    end
    task.wait()

    UI.BuildSettingsTab(ctx)

    Core.State.Initialized = true
    Core.SetModuleStatus("Main", true, "v4.2 ZenUI (" .. selectedPlatform .. ")")

    local notifyMsg = (selectedPlatform == "Mobile")
        and "Đã nạp ZenUI Mobile! Dùng nút nổi MENU & COMBO để thao tác nhanh."
        or "Đã nạp ZenUI! F6: Macro Combo • F8: Tự Ngắm • Ctrl / RightShift: Ẩn/Hiện."
    UI.Notify(Core, "ZEN AUTO COMBO", notifyMsg, 4)
end

local function detectDevicePlatform()
    local UserInputService = game:GetService("UserInputService")
    local Workspace = game:GetService("Workspace")

    local okPlat, platEnum = pcall(function()
        return UserInputService:GetPlatform()
    end)
    if okPlat and platEnum then
        if platEnum == Enum.Platform.Android or platEnum == Enum.Platform.IOS then
            return "Mobile"
        elseif platEnum == Enum.Platform.Windows or platEnum == Enum.Platform.OSX or platEnum == Enum.Platform.Linux then
            if not UserInputService.TouchEnabled then
                return "PC"
            end
        end
    end

    local cam = Workspace.CurrentCamera
    local vpX = cam and cam.ViewportSize.X or 1280
    if UserInputService.TouchEnabled then
        if not UserInputService.KeyboardEnabled or not UserInputService.MouseEnabled or vpX <= 1024 then
            return "Mobile"
        end
    end
    return "PC"
end

local autoPlatform = detectDevicePlatform()
task.spawn(launchWithPlatform, autoPlatform)

return ctx
