-- Fitur tambahan Auto DirtFarm: platform samping, ambil dari storage, buang item,
-- panen/tanam seed, dan banyak world.
return function(D)
    local floor = math.floor

    local function splitList(s)
        local out = {}
        for part in string.gmatch(tostring(s or ""), "[^,%s]+") do out[#out + 1] = part end
        return out
    end

    function D:_worldList()
        return splitList(self:_cfg("dirtWorlds"))
    end

    -- ---------- pindah world ----------

    function D:_travel(name, live)
        local a = self.adapter
        if string.upper(a:getWorldName()) == string.upper(name) then return true end
        self._travelling = true
        if self.autoMagnet then self.autoMagnet:stopAuto("DIRT") end
        a:releaseInput()
        self:_set("TRAVEL", "Masuk world " .. name)
        local ok, err = a:enterWorld(name)
        local arrived = false
        if ok then
            local t0 = os.clock()
            while live() and os.clock() - t0 < 12 do
                if string.upper(a:getWorldName()) == string.upper(name) and a:isCharacterReady() then
                    arrived = true
                    break
                end
                task.wait(0.25)
            end
        end
        task.wait(1.0)
        self._travelling = false
        self:_progress()
        if live() and self.autoMagnet then self.autoMagnet:startAuto("DIRT") end
        if arrived then return true end
        return false, "Gagal masuk world " .. name .. ": " .. tostring(err or "timeout")
    end

    -- ---------- platform ----------

    function D:_isPlatformItem(id)
        local it = self.adapter:getItem(id)
        return it ~= nil and it.platform == true
    end

    function D:_platformId()
        local cfg = floor(tonumber(self:_cfg("dirtPlatformId")) or 0)
        if cfg > 0 then return cfg end
        local a = self.adapter
        local items = a.st and a.st.Items
        if type(items) ~= "table" then return 0 end
        for id in pairs(items) do
            if type(id) == "number" and self:_isPlatformItem(id) and a:getInventoryCount(id) > 0 then
                return id
            end
        end
        return 0
    end

    local function sides(P)
        return { { x = P.x0 + 1, stand = P.x0 + 2 }, { x = P.x1 - 1, stand = P.x1 - 2 } }
    end

    function D:_platformsNeeded(P)
        local n = 0
        for k = 1, P.N - 1 do
            for _, s in ipairs(sides(P)) do
                if not self.adapter:isPlatform(s.x, P.ys[k]) then n = n + 1 end
            end
        end
        for y = P.topY - 2, 2, -2 do
            for _, s in ipairs(sides(P)) do
                if not self.adapter:isPlatform(s.x, y) then n = n + 1 end
            end
        end
        return n
    end

    -- Tangga platform di atas lahan, dipasang dari bawah ke atas seperti contoh (sampai y=2).
    -- Gagal = hanya peringatan, farm tetap jalan.
    function D:_placeUpperPlatforms(P, live)
        if self:_cfg("dirtPlatforms") ~= true then return end
        local a = self.adapter
        for _, s in ipairs(sides(P)) do
            for y = P.topY - 2, 2, -2 do
                if not live() then return end
                if not a:isPlatform(s.x, y) then
                    self:_set("PLATFORM", string.format("Pasang platform atas (%d,%d)", s.x, y))
                    local id = self:_platformId()
                    local ok, err = false, "platform habis"
                    if a:getTileFg(s.x, y) ~= 0 then
                        err = "tile terisi"
                    elseif id > 0 and a:getInventoryCount(id) > 0 then
                        ok, err = self:_stand(s.x, y + 1, live)
                        if ok then ok, err = a:placeTile("fg", s.x, y, id) end
                    end
                    if not ok then
                        self:_log("WARN", string.format("Platform atas (%d,%d) dilewati: %s", s.x, y, tostring(err)))
                        break
                    end
                    self:_progress()
                    task.wait(0.2)
                end
            end
        end
    end

    -- Dipanggil sebelum menggali, saat karakter masih di atas.
    function D:_restockPlatforms(P, live)
        if self:_cfg("dirtPlatforms") ~= true then return true end
        local a = self.adapter
        local need = self:_platformsNeeded(P)
        local id = self:_platformId()
        local function missing()
            return need - (id > 0 and a:getInventoryCount(id) or 0)
        end
        if missing() <= 0 then return true end
        local storage = splitList(self:_cfg("dirtStorageWorld"))[1]
        if not storage then
            return false, string.format("Platform kurang %d. Isi inventory atau isi Storage World", missing())
        end

        local farm = a:getWorldName()
        local ok, err = self:_travel(storage, live)
        if not ok then return false, err end

        local failed, deadline = {}, os.clock() + 90
        while live() and missing() > 0 and os.clock() < deadline do
            local target
            for _, d in ipairs(a:getDrops()) do
                local match = (id > 0 and d.id == id) or (id == 0 and self:_isPlatformItem(d.id))
                if match and d.uid ~= nil and (tonumber(d.n) or 0) > 0 and not failed[d.uid] then
                    target = d
                    break
                end
            end
            if not target then break end
            id = target.id
            a:findPath(floor(tonumber(target.x or target.X) or 0), floor(tonumber(target.y or target.Y) or 0), 1.2, live)
            local got = a:takeDrop(target, math.min(tonumber(target.n) or 0, missing()))
            if not got then failed[target.uid] = true end
            self:_progress()
            task.wait(0.3)
        end

        ok, err = self:_travel(farm, live)
        if not ok then return false, err end
        if missing() > 0 then
            return false, string.format("Platform di storage tidak cukup, kurang %d", missing())
        end
        return true
    end

    -- Pasang platform di kolom kiri dan kanan pada baris tanah lantai k.
    function D:_placePlatforms(P, k, live)
        if self:_cfg("dirtPlatforms") ~= true or k >= P.N then return true end
        local a = self.adapter
        local y = P.ys[k]
        for _, s in ipairs(sides(P)) do
            if not a:isPlatform(s.x, y) then
                self:_set("PLATFORM", string.format("Pasang platform (%d,%d)", s.x, y))
                local id = self:_platformId()
                if id <= 0 or a:getInventoryCount(id) <= 0 then return false, "Platform habis" end
                local ok, err = self:_stand(s.stand, y - 1, live)
                if not ok then return false, err end
                ok, err = self:_clearTile(s.x, y, live, { fgOnly = true })
                if not ok then return false, err end
                ok, err = a:placeTile("fg", s.x, y, id)
                if not ok then return false, "Pasang platform gagal: " .. tostring(err) end
                self:_progress()
                task.wait(0.2)
            end
        end
        -- ujung satunya juga dilubangi; lubang turun dibuat oleh _descend
        local edge = (k % 2 == 1) and P.x0 or P.x1
        if a:getTileFg(edge, y) ~= 0 then
            local inner = edge == P.x0 and edge + 1 or edge - 1
            local ok, err = self:_stand(inner, y - 1, live)
            if not ok then return false, err end
            ok, err = self:_clearTile(edge, y, live, { fgOnly = true })
            if not ok then return false, err end
        end
        return true
    end

    -- ---------- lava ----------

    function D:_clearLava(P, k, live)
        local a = self.adapter
        local y = P.ys[k]
        for x = P.x0, P.x1 do
            if a:isHazard(x, y) then
                local stand = x > P.x0 and x - 1 or x + 1
                local ok, err = self:_stand(stand, y - 1, live)
                if not ok then return false, err end
                ok, err = self:_ensureSolid(x, y, live)
                if not ok then return false, err end
            end
        end
        return true
    end

    -- ---------- buang item ----------

    function D:_trash()
        if self:_cfg("dirtTrash") ~= true then return end
        local a = self.adapter
        local remote = self:_cfg("dirtTrashRemote")
        local keep = floor(tonumber(self:_cfg("dirtTrashKeep")) or 100)

        local function throw(id, n)
            if n <= 0 or self._trashBroken then return end
            local ok, _, err = a:trashItem(id, n, remote)
            if not ok then
                self._trashBroken = true
                self:_log("WARN", "Buang item dimatikan untuk sesi ini: " .. tostring(err))
            end
            self:_progress()
        end

        -- sampah: dibuang semua
        for _, s in ipairs(splitList(self:_cfg("dirtTrashIds"))) do
            local id = tonumber(s)
            if id then throw(id, a:getInventoryCount(id)) end
        end
        -- block dirt dan seed: hanya kelebihannya
        for _, id in ipairs({ self:_blockId(), floor(tonumber(self:_cfg("dirtSeedId")) or 0) }) do
            if id > 0 then
                local count = a:getInventoryCount(id)
                if count > 195 then throw(id, count - keep) end
            end
        end
    end

    -- ---------- seed ----------

    function D:_isFarmTree(x, y)
        return (tonumber(self:_cfg("dirtSeedId")) or 0) > 0 and self.adapter:getTreeAt(x, y) ~= nil
    end

    -- Panen pohon matang lalu tanam lagi di baris paling atas. Gagal = hanya peringatan.
    function D:_tendSeeds(P, live)
        local a = self.adapter
        local seed = floor(tonumber(self:_cfg("dirtSeedId")) or 0)
        if seed <= 0 then return end
        local count = floor(tonumber(self:_cfg("dirtSeedCount")) or 24)
        local row = P.ys[1] - 1
        for x = P.x0 + 2, math.min(P.x1 - 2, P.x0 + 1 + count) do
            if not live() then return end
            local ripe = a:isTreeRipe(x, row)
            local empty = a:getTileFg(x, row) == 0 and a:getInventoryCount(seed) > 0 and self:_solidAt(x, row + 1)
            if ripe or empty then
                self:_set("SEED", string.format("%s (%d,%d)", ripe and "Panen" or "Tanam", x, row))
                local ok, err = self:_stand(x - 1, row, live)
                if ok and ripe then
                    ok, err = self:_clearTile(x, row, live, { fgOnly = true })
                    if ok then self:_collect(live) end
                end
                if ok and a:getTileFg(x, row) == 0 and a:getInventoryCount(seed) > 0 then
                    ok, err = a:plantSeed(seed, x, row)
                    task.wait(0.2)
                end
                if not ok then
                    self:_log("WARN", "Seed dilewati: " .. tostring(err))
                    return
                end
                self:_progress()
            end
        end
    end
end
