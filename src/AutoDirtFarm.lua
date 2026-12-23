local AutoDirtFarm = {}
AutoDirtFarm.__index = AutoDirtFarm

local floor, abs = math.floor, math.abs

-- Satu lubang turun per lantai, di kolom paling ujung (lantai ganjil kanan, genap kiri)
local function descentCol(P, k)
    if k % 2 == 1 then return P.x1 end
    return P.x0
end

function AutoDirtFarm.new(deps)
    local self = setmetatable({}, AutoDirtFarm)
    self.adapter = deps.adapter
    self.config = deps.config
    self.autoMagnet = deps.autoMagnet
    self.rotation = deps.rotation
    self.autoPNB = deps.autoPNB
    self.logger = deps.logger
    self.errorHandler = deps.errorHandler

    self.running = false
    self.paused = false
    self._runToken = 0
    self.state = "IDLE"
    self.activity = "Idle"
    self.lastError = "None"
    self.floor = 0
    self.totalFloors = 0
    self.plan = nil
    self.startedAt = 0
    self.stoppedDurationSec = 0
    self.stats = { dug = 0, filled = 0, swept = 0 }
    self._detectedBlock = nil
    self._lastProgressAt = os.clock()
    self._consecutiveErrors = 0
    self._listeners = {}
    self._unsubs = {}
    return self
end

-- ---------- util ----------

function AutoDirtFarm:subscribeMonitor(cb)
    if type(cb) == "function" then
        table.insert(self._listeners, cb)
    end
    return function()
        for i, fn in ipairs(self._listeners) do
            if fn == cb then
                table.remove(self._listeners, i)
                break
            end
        end
    end
end

function AutoDirtFarm:_emit()
    for _, cb in ipairs(self._listeners) do
        pcall(cb)
    end
end

function AutoDirtFarm:_log(status, msg)
    if self.logger then
        self.logger:log(status, msg)
    end
end

function AutoDirtFarm:_set(state, activity)
    self.state = state
    if activity then
        self.activity = activity
    end
    self:_emit()
end

function AutoDirtFarm:_progress()
    self._lastProgressAt = os.clock()
end

function AutoDirtFarm:_isTokenValid(token)
    return self.running and self._runToken == token
end

function AutoDirtFarm:_cfg(key)
    return self.config:get(key)
end

-- Checkpoint disimpan per tile ke config akun. Kondisi tile di world tetap
-- menjadi sumber kebenaran: tile yang sudah kosong tidak dipukul ulang.
function AutoDirtFarm:_planSignature(P)
    return table.concat({ P.x0, P.x1, P.topY, P.N, P.W, P.H, P.stagingX or 37, P.buildStartX or 36 }, ":")
end

function AutoDirtFarm:_saveCheckpoint(P, k, x, y, action)
    if not self.config or not P then return false end
    local cp = {
        signature = self:_planSignature(P),
        floor = tonumber(k) or 0,
        x = tonumber(x) or 0,
        y = tonumber(y) or 0,
        action = tostring(action or "tile"),
        updatedAt = os.time(),
    }
    local ok = self.config:set("dirtCheckpoint", cp)
    if ok then
        local callOk, saveOk, saveErr = pcall(self.config.save, self.config)
        if not callOk or saveOk ~= true then
            self:_log("WARN", "Checkpoint belum tersimpan ke disk: " .. tostring(saveErr or saveOk))
        end
    end
    self.checkpoint = cp
    return ok == true
end

function AutoDirtFarm:_clearCheckpoint()
    if not self.config then return end
    self.config:set("dirtCheckpoint", {})
    pcall(self.config.save, self.config)
    self.checkpoint = nil
end

function AutoDirtFarm:_blockId()
    local cfgId = floor(tonumber(self:_cfg("dirtBlockId")) or 0)
    if cfgId > 0 then
        return cfgId
    end
    return self._detectedBlock or 0
end

function AutoDirtFarm:_solidAt(x, y)
    local a = self.adapter
    local id = a:getTileFg(x, y)
    if not id or id == 0 then return false end
    if a:isHazard(x, y) then return false end
    local it = a:getItem(id)
    return it ~= nil and it.solid == true and not a:isSeedItem(id)
end

-- ---------- rencana ----------

function AutoDirtFarm:_buildPlan()
    local a = self.adapter
    local W, H = a:getWorldDimensions()
    if W <= 0 or H <= 0 then
        return nil, "World belum termuat"
    end

    -- Sisakan satu tile kosong di tepi paling kiri dan paling kanan world.
    -- Semua pemindaian, penggalian, dan pembangunan dibatasi ke area interior.
    if W < 4 then
        return nil, "World terlalu sempit: butuh minimal 4 kolom agar kedua tepi tetap kosong"
    end
    local x0, x1 = 1, W - 2
    local want = math.clamp(floor(tonumber(self:_cfg("dirtFloors")) or 28), 1, H)
    local ps = a:getPlayerState()
    local playerY = ps and floor(tonumber(ps.py) or 0) or 0
    local bestY, bestScore, bestSolid = nil, -1, 0
    local width = x1 - x0 + 1

    -- Cari baris permukaan: cukup banyak tanah padat dan ruang di atasnya
    -- relatif kosong. Kedekatan dengan karakter menjadi pemecah seri.
    for y = 1, H - 3 do
        local solid, aboveEmpty = 0, 0
        for x = x0, x1 do
            if self:_solidAt(x, y) then solid = solid + 1 end
            if (a:getTileFg(x, y - 1) or 0) == 0 then aboveEmpty = aboveEmpty + 1 end
        end
        local solidRatio, emptyRatio = solid / width, aboveEmpty / width
        if solidRatio >= 0.50 and emptyRatio >= 0.50 then
            local score = solidRatio * 100 + emptyRatio * 20
                - math.abs(y - (playerY + 1)) * 0.01
            if score > bestScore then
                bestScore, bestY, bestSolid = score, y, solid
            end
        end
    end

    if not bestY then
        return nil, "Permukaan tanah tidak terdeteksi. Pastikan world sudah termuat dan memiliki area tanah yang bisa diedit."
    end

    local ys = {}
    for k = 1, want do
        local y = bestY + (k - 1) * 2
        if y > H - 3 then break end
        local prot = 0
        for x = x0, x1 do
            if a:isProtectedTile(x, y) then prot = prot + 1 end
        end
        if prot * 2 > width then break end
        ys[#ys + 1] = y
    end
    if #ys == 0 then
        return nil, "Tidak ada baris yang bisa dikerjakan (bedrock / world terkunci / Y terlalu bawah)"
    end

    self:_log("INFO", string.format(
        "Area otomatis terdeteksi: X %d-%d, Y mulai %d (%d/%d tile tanah terdeteksi); staging X=37, awal lantai X=36",
        x0, x1, bestY, bestSolid, width))
    return { x0 = x0, x1 = x1, topY = bestY, ys = ys, N = #ys, want = want, W = W, H = H, stagingX = math.clamp(37, x0, x1), buildStartX = math.clamp(36, x0, x1) }
end

function AutoDirtFarm:_floorDone(P, k)
    local a = self.adapter
    local y, cy = P.ys[k], P.ys[k] - 1
    for x = P.x0, P.x1 do
        if (a:getTileFg(x, cy) or 1) ~= 0 then return false end
    end
    if k < P.N then
        local dc = descentCol(P, k)
        if (a:getTileFg(dc, y) or 1) ~= 0 or (a:getTileFg(dc, y + 1) or 1) ~= 0 then
            return false
        end
    end
    return true
end

-- ---------- gerak ----------

function AutoDirtFarm:_waitGrounded(live, maxSec)
    local a = self.adapter
    local t0 = os.clock()
    while live() and os.clock() - t0 < (maxSec or 2) do
        local ps = a:getPlayerState()
        if ps and ps.grounded then return true end
        task.wait(0.05)
    end
    local ps = a:getPlayerState()
    return ps ~= nil and ps.grounded
end

function AutoDirtFarm:_stand(x, y, live)
    local a = self.adapter
    for _ = 1, 4 do
        if not live() then return false, "cancelled" end
        local ps = a:getPlayerState()
        if not ps or ps.dead then return false, "Karakter tidak tersedia" end
        local fx, fy = a:getFeetTile()
        if fx == x and fy == y and ps.grounded then
            a:releaseInput()
            return true
        end
        if ps.grounded then
            a:findPath(x, y, 0.5, live)
        end
        self:_waitGrounded(live, 2.0)
        self:_progress()
    end
    local fx, fy = a:getFeetTile()
    if fx == x and fy == y then return true end
    return false, string.format("Gagal berdiri di (%d,%d); posisi sekarang (%s,%s)",
        x, y, tostring(fx), tostring(fy))
end

-- ---------- aksi tile ----------

-- Pecahkan fg lalu (opsional) background. Background hanya dipecah di bawah permukaan.
function AutoDirtFarm:_clearTile(x, y, live, opts)
    local a = self.adapter
    local P = self.plan
    if P and (x < P.x0 or x > P.x1 or y < 0 or y >= P.H) then
        return false, string.format("Tile (%d,%d) di luar area kerja yang diizinkan", x, y)
    end
    local delay = math.max(50, tonumber(self:_cfg("dirtHitDelayMs")) or 200) / 1000
    local layers = { "fg" }
    local bgOk = self:_cfg("dirtDigBg") == true
        and not (opts and opts.fgOnly)
        and self.plan ~= nil and y >= self.plan.topY
    if bgOk then layers[2] = "bg" end

    for _, layer in ipairs(layers) do
        local hits, maxHits = 0, nil
        while live() do
            local id = (layer == "fg") and a:getTileFg(x, y) or a:getTileBg(x, y)
            if id == nil then return false, "Tile di luar world" end
            if id == 0 then break end
            if layer == "fg" and a:isProtectedTile(x, y) then
                return false, string.format("Tile (%d,%d) dilindungi / tidak bisa dipecah", x, y)
            end
            if not a:canEdit(x, y, false) then
                return false, string.format("Tile (%d,%d) terkunci", x, y)
            end
            if not a:isWithinReach(x, y, a:getPunchRange() - 0.1) then
                return false, string.format("Tile (%d,%d) di luar jangkauan pukul", x, y)
            end
            local it = a:getItem(id)
            maxHits = maxHits or ((tonumber(it and it.hits) or 4) * 3 + 8)

            local ok, err = a:hitTile(x, y)
            hits = hits + 1
            self:_progress()
            if not ok and hits >= 4 then
                return false, string.format("Pukul (%d,%d) gagal: %s", x, y, tostring(err))
            end
            task.wait(delay)

            local now = (layer == "fg") and a:getTileFg(x, y) or a:getTileBg(x, y)
            if now == 0 then
                if layer == "fg" then
                    self.stats.dug = self.stats.dug + 1
                    if not self._detectedBlock and it and it.solid and not a:isSeedItem(id) then
                        self._detectedBlock = id
                    end
                end
                break
            end
            if hits > maxHits then
                return false, string.format("Tile (%d,%d) tidak pecah setelah %d pukulan", x, y, hits)
            end
        end
        if layer == "fg" and (a:getTileFg(x, y) or 0) == 0 then
            self:_saveCheckpoint(self.plan, self.floor, x, y, "break")
        elseif layer == "bg" and (a:getTileBg(x, y) or 0) == 0 then
            self:_saveCheckpoint(self.plan, self.floor, x, y, "background")
        end
    end
    if not live() then return false, "cancelled" end
    return true
end

function AutoDirtFarm:_collect(live)
    local m = self.autoMagnet
    if not m then return end
    pcall(m.collect, m, { force = true, reason = "DIRT", shouldContinue = live, maxStacks = 40 })
end

function AutoDirtFarm:_placeBlock(x, y, live)
    local a = self.adapter
    local P = self.plan
    if P and (x < P.x0 or x > P.x1 or y < 0 or y >= P.H) then
        return false, string.format("Pemasangan (%d,%d) ditolak: di luar area interior", x, y)
    end
    local W = select(1, a:getWorldDimensions())
    if x <= 0 or x >= W - 1 then
        return false, string.format("Pemasangan di tepi world (%d,%d) dilarang; tepi harus tetap kosong", x, y)
    end
    local id = self:_blockId()
    if id <= 0 then
        return false, "Block ID belum diketahui (isi Block ID di setelan Auto Dirt)"
    end
    local t0 = os.clock()
    while a:getInventoryCount(id) <= 0 do
        if not live() then return false, "cancelled" end
        self:_collect(live)
        if a:getInventoryCount(id) > 0 then break end
        if os.clock() - t0 > 6 then
            return false, string.format("Block %s habis, butuh untuk menambal (%d,%d). Tambah block lalu RESUME",
                a:getItemName(id), x, y)
        end
        task.wait(0.4)
    end
    if not a:isWithinReach(x, y, a:getBuildRange() - 0.1) then
        return false, string.format("Tile tambal (%d,%d) di luar jangkauan", x, y)
    end
    if a:overlapsPlayer(x, y) then
        return false, string.format("Tile tambal (%d,%d) menimpa karakter", x, y)
    end
    local ok, err = a:placeTile("fg", x, y, id)
    if not ok then
        return false, string.format("Pasang block (%d,%d) gagal: %s", x, y, tostring(err))
    end
    self.stats.filled = self.stats.filled + 1
    self:_progress()
    self:_saveCheckpoint(self.plan, self.floor, x, y, "place")
    task.wait(0.15)
    return true
end

-- Pastikan tile ini padat & aman (bukan kosong / lava / pohon)
function AutoDirtFarm:_ensureSolid(x, y, live)
    local a = self.adapter
    if self:_solidAt(x, y) then return true end
    local id = a:getTileFg(x, y)
    if id == nil then return true end
    if id ~= 0 then
        if a:isProtectedTile(x, y) then return true end
        local ok, err = self:_clearTile(x, y, live, { fgOnly = true })
        if not ok then return false, err end
    end
    if self:_cfg("dirtFillGaps") ~= true then
        return false, string.format("Celah di (%d,%d) dan Tambal Celah dimatikan", x, y)
    end
    return self:_placeBlock(x, y, live)
end

-- ---------- lorong ----------

function AutoDirtFarm:_digCorridor(P, k, ax, live)
    local a = self.adapter
    local y = P.ys[k]
    local cy = y - 1
    self:_set("DIG", string.format("Lantai %d/%d: gali lorong y=%d", k, P.N, cy))

    -- Bagi lorong menjadi beberapa segmen pada tile yang tidak dapat diedit.
    -- Dengan begitu worker tidak terus memukul tile terlindungi dan tetap
    -- mencoba mengerjakan segmen lain dari sisi yang dapat dijangkau.
    local segments, segStart = {}, nil
    for x = P.x0, P.x1 + 1 do
        local blocked = false
        if x <= P.x1 then
            local id = a:getTileFg(x, cy)
            blocked = id ~= nil and id ~= 0
                and (a:isProtectedTile(x, cy) or not a:canEdit(x, cy, false))
        end
        if blocked then
            if segStart then
                table.insert(segments, { x0 = segStart, x1 = x - 1 })
                segStart = nil
            end
        elseif x <= P.x1 then
            if not segStart then segStart = x end
        elseif segStart then
            table.insert(segments, { x0 = segStart, x1 = x - 1 })
        end
    end

    if #segments == 0 then
        return false, string.format("Tidak ada lorong yang bisa dibuka pada y=%d; seluruh jalur terhalang tile terkunci", cy)
    end

    -- Prioritaskan segmen terdekat dari posisi karakter saat ini. Seluruh
    -- segmen tetap diproses; titik awal bukan lagi satu koordinat wajib.
    local order = (k % 2 == 1) and { -1, 1 } or { 1, -1 }
    local gap = math.clamp(floor(tonumber(self:_cfg("dirtPunchGap")) or 2), 1, 2)
    local fx = a:getFeetTile()
    fx = tonumber(fx) or tonumber(ax) or math.floor((P.x0 + P.x1) / 2)
    table.sort(segments, function(left, right)
        local function distance(seg)
            if fx < seg.x0 then return seg.x0 - fx end
            if fx > seg.x1 then return fx - seg.x1 end
            return 0
        end
        return distance(left) < distance(right)
    end)

    for _, seg in ipairs(segments) do
        if not live() then return false, "cancelled" end
        local sx = math.clamp(floor(fx), seg.x0, seg.x1)
        local ok, err = self:_stand(sx, cy, live)
        if not ok then
            return false, string.format("Tidak dapat mencapai segmen lorong X %d-%d: %s", seg.x0, seg.x1, tostring(err))
        end

        for _, dir in ipairs(order) do
            local x = sx
            while live() do
                local nx = x + dir
                if nx < seg.x0 or nx > seg.x1 then break end

                local solid, solidErr = self:_ensureSolid(nx, y, live)
                if not solid then return false, solidErr end

                if (a:getTileFg(nx, cy) or 1) ~= 0 or self:_cfg("dirtDigBg") == true then
                    local standX = nx - dir * gap
                    if (standX - sx) * dir < 0 then standX = sx end
                    local stood, standErr = self:_stand(standX, cy, live)
                    if not stood then return false, standErr end
                    if not a:isWithinReach(nx, cy, a:getPunchRange() - 0.1) then
                        stood, standErr = self:_stand(nx - dir, cy, live)
                        if not stood then return false, standErr end
                    end
                    local cleared, clearErr = self:_clearTile(nx, cy, live)
                    if not cleared then return false, clearErr end
                end

                self:_collect(live)
                x = nx
            end

            if x ~= sx then
                local stood, standErr = self:_stand(x, cy, live)
                if not stood then return false, standErr end
                self:_collect(live)
            end
        end
        fx = a:getFeetTile()
        fx = tonumber(fx) or sx
    end

    if not live() then return false, "cancelled" end
    return true
end

function AutoDirtFarm:_descend(P, k, live)
    local a = self.adapter
    local y, dc = P.ys[k], descentCol(P, k)
    self:_set("DESCEND", string.format("Turun lantai %d -> %d (kolom %d)", k, k + 1, dc))

    local holeOpen = (a:getTileFg(dc, y) or 1) == 0
    local lowOpen = (a:getTileFg(dc, y + 1) or 1) == 0

    if not holeOpen then
        local ok, err = self:_stand(dc, y - 1, live)
        if not ok then return false, err end
        ok, err = self:_clearTile(dc, y, live)
        if not ok then return false, err end
        self:_waitGrounded(live, 2.5)
    end

    if not lowOpen then
        local ok, err = self:_stand(dc, y, live)
        if not ok then return false, err end
        -- pijakan tempat mendarat harus padat (bukan lava / bolong)
        ok, err = self:_ensureSolid(dc, y + 2, live)
        if not ok then return false, err end
        ok, err = self:_clearTile(dc, y + 1, live)
        if not ok then return false, err end
        self:_waitGrounded(live, 2.5)
    end

    local ok, err = self:_stand(dc, y + 1, live)
    if not ok then return false, err end
    self:_collect(live)
    return true
end

-- ---------- sapu drop ----------

function AutoDirtFarm:_sweepDrops(P, live)
    local a = self.adapter
    local failed = {}
    local deadline = os.clock() + 120
    local yMin, yMax = P.ys[1] - 2, P.ys[P.N] + 2

    while live() and os.clock() < deadline do
        local ps = a:getPlayerState()
        if not ps then break end
        local list = {}
        for _, d in ipairs(a:getDrops()) do
            local dx, dy = tonumber(d.x or d.X), tonumber(d.y or d.Y)
            if d.uid ~= nil and dx and dy and (tonumber(d.n) or 0) > 0 and not failed[d.uid]
                and dx >= P.x0 and dx < P.x1 + 1 and dy >= yMin and dy <= yMax then
                table.insert(list, {
                    d = d, x = floor(dx), y = floor(dy),
                    dist = abs(dx - ps.px) + 2 * abs(dy - ps.py),
                })
            end
        end
        if #list == 0 then break end
        table.sort(list, function(p, q) return p.dist < q.dist end)

        local t = list[1]
        self:_set("SWEEP", string.format("Ambil drop (%d,%d), sisa %d", t.x, t.y, #list))
        if a:isSolid(t.x, t.y) then
            failed[t.d.uid] = true
        else
            a:findPath(t.x, t.y, 1.2, live)
            self:_collect(live)
            task.wait(0.15)
            if (tonumber(t.d.n) or 0) > 0 then
                failed[t.d.uid] = true
            else
                self.stats.swept = self.stats.swept + 1
            end
        end
        self:_progress()
    end
end

function AutoDirtFarm:_countGaps(P)
    local gaps = 0
    for k = 1, P.N do
        local y = P.ys[k]
        local hole = k < P.N and descentCol(P, k) or nil
        for x = P.x0, P.x1 do
            if x ~= hole and not self:_solidAt(x, y) then
                gaps = gaps + 1
            end
        end
    end
    return gaps
end

-- ---------- loop ----------

-- Hasil: "done" | "retry", err | "fatal", err
function AutoDirtFarm:_work(P, live)
    local a = self.adapter
    local cp = self.config and self.config:get("dirtCheckpoint") or nil
    local signature = self:_planSignature(P)
    if type(cp) == "table" and cp.signature == signature and (tonumber(cp.floor) or 0) > 0 then
        self.checkpoint = cp
        self:_log("INFO", string.format(
            "Checkpoint ditemukan: lantai %d, tile (%d,%d), aksi %s. Memindai kondisi world agar tile selesai dilewati.",
            tonumber(cp.floor) or 0, tonumber(cp.x) or 0, tonumber(cp.y) or 0, tostring(cp.action or "tile")))
    elseif type(cp) == "table" and cp.signature and cp.signature ~= "" then
        self:_log("INFO", "Pengaturan area berubah; checkpoint lama diabaikan.")
        self:_clearCheckpoint()
    end
    local startK = 1
    for k = 1, P.N do
        if self:_floorDone(P, k) then startK = k + 1 else break end
    end
    if startK > P.N then
        return "done"
    end
    if startK > 1 then
        self:_log("INFO", string.format("Lanjut dari lantai %d (lantai 1-%d sudah selesai)", startK, startK - 1))
    end

    for k = startK, P.N do
        if not live() then return "retry", "cancelled" end
        self.floor = k
        -- Titik awal deterministik; _digCorridor membagi lorong pada
        -- penghalang permanen dan mengerjakan setiap segmen yang terjangkau.
        local ax = math.floor((P.x0 + P.x1) / 2)
        if k > 1 then ax = descentCol(P, k - 1) end

        local ok, err = self:_digCorridor(P, k, ax, live)
        if not ok then return "retry", err end

        if k < P.N then
            ok, err = self:_descend(P, k, live)
            if not ok then return "retry", err end
        end
        self._consecutiveErrors = 0
        self:_saveCheckpoint(P, math.min(k + 1, P.N), P.x0, P.ys[k], "floor-complete")
        self:_log("SUCCESS", string.format("Lantai %d/%d selesai", k, P.N))
    end

    -- Setelah seluruh lantai selesai, kembali ke titik staging otomatis.
    -- Lantai atas dimulai dari X=36 dan karakter diposisikan di X=37.
    if not live() then return "retry", "cancelled" end
    local buildX = P.buildStartX or 36
    local stagingX = P.stagingX or 37
    if buildX >= P.x0 and buildX <= P.x1 and not self:_solidAt(buildX, P.topY) then
        local ok, err = self:_ensureSolid(buildX, P.topY, live)
        if not ok then return "retry", "Gagal memastikan titik awal lantai X=36: " .. tostring(err) end
    end
    self:_set("RETURN", string.format("Kembali ke X=%d; titik awal lantai X=%d", stagingX, buildX))
    local returned, returnErr = self:_stand(stagingX, P.topY - 1, live)
    if not returned then return "retry", "Gagal kembali ke titik staging X=37: " .. tostring(returnErr) end
    self:_saveCheckpoint(P, P.N, buildX, P.topY, "return-build-start")
    self:_log("SUCCESS", string.format("Kembali ke X=%d. Titik awal lantai berikutnya X=%d", stagingX, buildX))
    return "done"
end

function AutoDirtFarm:_runLoop(token)
    local function live()
        return self:_isTokenValid(token) and not self.paused
    end

    while self:_isTokenValid(token) do
        if self.paused then
            task.wait(0.2)
        else
            local okC, why = self.adapter:isCharacterReady()
            if not okC then
                self:_set("WAITING", "Menunggu karakter: " .. tostring(why))
                task.wait(1.0)
            else
                local okRun, status, err = pcall(function()
                    local P, perr = self:_buildPlan()
                    if not P then return "fatal", perr end
                    self.plan = P
                    self.totalFloors = P.N
                    return self:_work(P, live)
                end)

                if not okRun then
                    self._consecutiveErrors = self._consecutiveErrors + 1
                    self.lastError = tostring(status)
                    self:_log("ERROR", "Worker error: " .. tostring(status))
                    if self._consecutiveErrors >= 5 then
                        self:stop("Error berulang: " .. tostring(status))
                        return
                    end
                    task.wait(1.5)
                elseif status == "done" then
                    local P = self.plan
                    if self:_cfg("dirtFinalSweep") == true and P then
                        self:_sweepDrops(P, live)
                    end
                    if not self:_isTokenValid(token) then return end
                    local gaps = P and self:_countGaps(P) or 0
                    self:_log("SUCCESS", string.format("Dirt Farm selesai: %d lantai, %d block pecah, %d ditambal",
                        self.totalFloors, self.stats.dug, self.stats.filled))
                    self:_clearCheckpoint()
                    self:stop(string.format("Selesai: %d lantai%s", self.totalFloors,
                        gaps > 0 and string.format(" (%d tile lahan belum padat)", gaps) or ""))
                    return
                elseif status == "fatal" then
                    self.lastError = tostring(err)
                    self:stop(tostring(err))
                    return
                else -- retry
                    if err ~= "cancelled" and live() then
                        self._consecutiveErrors = self._consecutiveErrors + 1
                        self.lastError = tostring(err)
                        self:_log("WARN", "Dicoba lagi: " .. tostring(err))
                        if self._consecutiveErrors >= 6 then
                            self:stop("Gagal berulang: " .. tostring(err))
                            return
                        end
                        self.adapter:releaseInput()
                        task.wait(1.0)
                    end
                end
            end
        end
    end
end

-- ---------- kontrol ----------

function AutoDirtFarm:_bindEvents()
    self:_unbindEvents()
    table.insert(self._unsubs, self.adapter:on("WorldClosed", function(reason)
        if self.running then self:stop("World disconnected: " .. tostring(reason or "Closed")) end
    end))
    table.insert(self._unsubs, self.adapter:on("ConnectionChanged", function(kind, msg)
        if self.running then self:stop("Connection lost (" .. tostring(kind) .. "): " .. tostring(msg)) end
    end))
end

function AutoDirtFarm:_unbindEvents()
    for _, unsub in ipairs(self._unsubs) do
        pcall(unsub)
    end
    table.clear(self._unsubs)
end

function AutoDirtFarm:_fail(msg)
    self.lastError = tostring(msg)
    self.state = "ERROR"
    self.activity = tostring(msg)
    self:_log("ERROR", "AUTO DIRT: " .. tostring(msg))
    self:_emit()
    return false, msg
end

function AutoDirtFarm:start()
    if self.running then
        if self.paused then return self:resume() end
        return false, "Auto Dirt Farm sudah berjalan"
    end
    if self.rotation and self.rotation.running then return self:_fail("Stop Auto Rotasi dulu") end
    if self.autoPNB and self.autoPNB.running then return self:_fail("Stop Auto PNB dulu") end

    local a = self.adapter
    if not a:isRotationApiReady() then
        local okConn = a:connect()
        if not okConn or not a:isRotationApiReady() then
            return self:_fail("API Growblox (world / tile / inventory) belum siap")
        end
    end
    local charOk, charErr = a:isCharacterReady()
    if not charOk then return self:_fail("Karakter belum siap: " .. tostring(charErr)) end

    local P, perr = self:_buildPlan()
    if not P then return self:_fail(perr) end

    self.plan = P
    self.totalFloors = P.N
    self.floor = 0
    self.checkpoint = self.config and self.config:get("dirtCheckpoint") or nil
    self._detectedBlock = nil
    for x = P.x0, P.x1 do
        local id = a:getTileFg(x, P.topY)
        if id and id ~= 0 and self:_solidAt(x, P.topY) then
            self._detectedBlock = id
            break
        end
    end

    self._runToken = self._runToken + 1
    local token = self._runToken
    self.running, self.paused = true, false
    self._consecutiveErrors = 0
    self.lastError = "None"
    self.startedAt = os.clock()
    self.stoppedDurationSec = 0
    self._lastProgressAt = os.clock()
    self.config:set("dirtEnabled", true)
    pcall(self.config.save, self.config) -- simpan setelan supaya auto resume memakai nilai yang sama

    self:_bindEvents()
    if self.autoMagnet then self.autoMagnet:startAuto("DIRT") end
    self:_set("INITIALIZING", "Mulai")
    self:_log("INIT", string.format("AUTO DIRT FARM START | x %d-%d | y mulai %d | %d lantai%s",
        P.x0, P.x1, P.topY, P.N,
        P.N < P.want and string.format(" (diminta %d, hanya muat %d)", P.want, P.N) or ""))

    task.spawn(function() self:_runLoop(token) end)
    task.spawn(function() -- watchdog macet
        while self:_isTokenValid(token) do
            task.wait(5)
            if self:_isTokenValid(token) and not self.paused and os.clock() - self._lastProgressAt > 90 then
                self:stop("Macet 90 detik tanpa progres. " .. tostring(self.activity))
                return
            end
        end
    end)
    return true
end

function AutoDirtFarm:stop(reason)
    self._runToken = self._runToken + 1
    if self.running and self.startedAt > 0 then
        self.stoppedDurationSec = math.max(0, os.clock() - self.startedAt)
    end
    self.running, self.paused = false, false
    self.adapter:releaseInput()
    self:_unbindEvents()
    if self.autoMagnet then self.autoMagnet:stopAuto("DIRT") end
    self.config:set("dirtEnabled", false)
    self.state = "STOPPED"
    self.activity = reason or "Stopped by user"
    self:_log("STOP", "AUTO DIRT FARM STOPPED: " .. tostring(self.activity))
    self:_emit()
    return true
end

function AutoDirtFarm:pause()
    if not self.running or self.paused then return false end
    self.paused = true
    self.adapter:releaseInput()
    self:_set("PAUSED", "Paused by user")
    self:_log("PAUSE", "AUTO DIRT FARM PAUSED")
    return true
end

function AutoDirtFarm:resume()
    if not self.running or not self.paused then return false end
    local ok, err = self.adapter:isCharacterReady()
    if not ok then return false, err end
    self.paused = false
    self._lastProgressAt = os.clock()
    self:_set("INITIALIZING", "Resuming...")
    self:_log("RESUME", "AUTO DIRT FARM RESUMED")
    return true
end

function AutoDirtFarm:resetStats()
    self.stats.dug, self.stats.filled, self.stats.swept = 0, 0, 0
    self.lastError = "None"
    self.floor = 0
    if self.running then self.startedAt = os.clock() else self.startedAt = 0 end
    self.stoppedDurationSec = 0
    self:_emit()
end

function AutoDirtFarm:getRuntimeSec()
    if self.running and self.startedAt > 0 then
        return math.max(0, os.clock() - self.startedAt)
    end
    return self.stoppedDurationSec or 0
end

function AutoDirtFarm:getLiveSnapshot()
    local a = self.adapter
    local status = "OFF"
    if self.running then status = self.paused and "PAUSED" or "ON" end
    local id = self:_blockId()
    local cnt = id > 0 and a:getInventoryCount(id) or 0
    local P = self.plan
    local fx, fy = a:getFeetTile()
    return {
        dirtStatus = status,
        state = self.state,
        activity = self.activity,
        floorText = string.format("%d / %d", self.floor, self.totalFloors),
        planText = P and string.format("x %d-%d | y %d..%d", P.x0, P.x1, P.topY, P.ys[P.N]) or "-",
        blockText = id > 0 and string.format("%s (#%d) x%d", a:getItemName(id), id, cnt) or "belum diketahui",
        posText = (fx and fy) and string.format("%d, %d", fx, fy) or "-, -",
        dug = self.stats.dug,
        filled = self.stats.filled,
        swept = self.stats.swept,
        runtimeSec = self:getRuntimeSec(),
        lastError = self.lastError,
    }
end

function AutoDirtFarm:cleanup()
    self:stop("Module cleanup")
end

return AutoDirtFarm
