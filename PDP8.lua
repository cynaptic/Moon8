local PDP8 = {}
PDP8.__index = PDP8

local MASK12 = 0xFFF
local MASK13 = 0x1FFF

local function mask(v) return v & MASK12 end

function PDP8.new()
    local self = setmetatable({}, PDP8)

    self.field = {}
    for f = 0, 7 do
        self.field[f] = {}
        for i = 0, 4095 do self.field[f][i] = 0 end
    end
    self.core = self.field[0]

    self.df         = 0
    self.if_reg     = 0
    self.ib         = 0
    self.ib_pending = false
    self.sf         = 0

    self.ac      = 0
    self.link    = 0
    self.pc      = 0x80
    self.sr      = 0
    self.running = false
    self.cycles  = 0

    self.kbd_flag  = false
    self.kbd_buf   = 0
    self.tty_flag  = true
    self.input_buf = {}

    self.ptr_flag = false
    self.ptr_buf  = 0
    self.ptr_data = nil
    self.ptr_pos  = 0

    self.tty = nil
    return self
end

function PDP8:attach_tty(tty)
    self.tty = tty
end

function PDP8:deposit(addr, value)
    self.core[addr & MASK12] = value & MASK12
end

function PDP8:examine(addr)
    return self.core[addr & MASK12]
end

function PDP8:deposit_field(field, addr, value)
    self.field[field & 7][addr & MASK12] = value & MASK12
end

function PDP8:examine_field(field, addr)
    return self.field[field & 7][addr & MASK12]
end

function PDP8:load(program)
    for _, entry in ipairs(program) do
        self:deposit(entry[1], entry[2])
    end
end

function PDP8:input(text)
    for i = 1, #text do
        self.input_buf[#self.input_buf + 1] = string.byte(text, i)
    end
end

local function eff_addr(self, ir, fetch_pc)
    local offset = ir & 0x7F
    local page   = (ir & 0x80) ~= 0
    local indir  = (ir & 0x100) ~= 0

    local if_mem = self.field[self.if_reg]

    local addr
    if page then
        addr = (fetch_pc & 0xF80) | offset
    else
        addr = offset
    end

    if indir then

        if addr >= 0x08 and addr <= 0x0F then
            if_mem[addr] = mask(if_mem[addr] + 1)
        end
        addr = if_mem[addr]
    end
    return addr & MASK12
end

local function exec_opr(self, ir)
    if (ir & 0x100) == 0 then

        if (ir & 0x080) ~= 0 then self.ac   = 0 end
        if (ir & 0x040) ~= 0 then self.link = 0 end

        if (ir & 0x020) ~= 0 then self.ac   = self.ac ~ MASK12 end
        if (ir & 0x010) ~= 0 then self.link = self.link ~ 1 end

        if (ir & 0x001) ~= 0 then
            local s = self.ac + 1
            self.ac = mask(s)
            if s > MASK12 then self.link = self.link ~ 1 end
        end

        local rar   = (ir & 0x008) ~= 0
        local ral   = (ir & 0x004) ~= 0
        local twice = (ir & 0x002) ~= 0
        if rar or ral then
            local c = (self.link << 12) | self.ac
            local n = twice and 2 or 1
            if rar then
                c = ((c >> n) | (c << (13 - n))) & MASK13
            else
                c = ((c << n) | (c >> (13 - n))) & MASK13
            end
            self.ac   = c & MASK12
            self.link = (c >> 12) & 1
        elseif twice then

            self.ac = ((self.ac & 0x3F) << 6) | ((self.ac >> 6) & 0x3F)
        end

    elseif (ir & 0x001) == 0 then

        local rev = (ir & 0x008) ~= 0
        local skip
        if not rev then

            skip = false
            if (ir & 0x040) ~= 0 and (self.ac & 0x800) ~= 0 then skip = true end
            if (ir & 0x020) ~= 0 and self.ac == 0              then skip = true end
            if (ir & 0x010) ~= 0 and self.link ~= 0            then skip = true end
        else

            skip = true
            if (ir & 0x040) ~= 0 and (self.ac & 0x800) ~= 0 then skip = false end
            if (ir & 0x020) ~= 0 and self.ac == 0              then skip = false end
            if (ir & 0x010) ~= 0 and self.link ~= 0            then skip = false end
        end
        if skip then self.pc = mask(self.pc + 1) end
        if (ir & 0x080) ~= 0 then self.ac = 0 end
        if (ir & 0x004) ~= 0 then self.ac = self.ac | self.sr end
        if (ir & 0x002) ~= 0 then self.running = false end

    else

        if (ir & 0x080) ~= 0 then self.ac = 0 end
    end
end

local function exec_iot(self, ir)
    local dev  = (ir >> 3) & 0x3F
    local func = ir & 0x07

    if self.tty then
        if dev == 3 then self.tty:handle_kbd(self, func); return end
        if dev == 4 then self.tty:handle_tty(self, func); return end
    end

    if dev == 0 then

    elseif dev == 1 then

        if (func & 1) ~= 0 then
            if self.ptr_flag then self.pc = mask(self.pc + 1) end
        end

        if (func & 2) ~= 0 then
            self.ac = self.ac | self.ptr_buf
            self.ptr_flag = false
        end

        if (func & 4) ~= 0 then
            self.ptr_flag = false
            if self.ptr_data and self.ptr_pos < #self.ptr_data then
                self.ptr_pos = self.ptr_pos + 1
                self.ptr_buf = string.byte(self.ptr_data, self.ptr_pos)
                self.ptr_flag = true
            else
                self.ptr_buf = 0
            end
        end

    elseif dev == 3 then

        if (func & 1) ~= 0 then
            if self.kbd_flag then self.pc = mask(self.pc + 1) end
        end
        if (func & 2) ~= 0 then
            self.ac = 0; self.kbd_flag = false
        end
        if (func & 4) ~= 0 then
            self.ac = self.ac | self.kbd_buf
        end

    elseif dev == 4 then

        if (func & 1) ~= 0 then
            if self.tty_flag then self.pc = mask(self.pc + 1) end
        end
        if (func & 2) ~= 0 then
            self.tty_flag = false
        end
        if (func & 4) ~= 0 then
            io.write(string.char(self.ac & 0x7F))
            io.flush()
            self.tty_flag = true
        end

    elseif dev >= 16 and dev <= 23 then

        local n = (dev - 16) & 7

        if (func & 4) ~= 0 then
            if dev == 17 then

                self.ac = self.ac | (self.df << 3)
            elseif dev == 18 then

                self.ac = self.ac | (self.if_reg << 3)
            elseif dev == 19 then

                self.ac = self.ac | (self.sf << 3)
            elseif dev == 20 then

                self.ib = (self.sf >> 3) & 7
                self.ib_pending = true
                self.df = self.sf & 7
            end
        end

        if (func & 1) ~= 0 then
            self.df = n
        end

        if (func & 2) ~= 0 then
            self.ib = n
            self.ib_pending = true
        end
    end
end

function PDP8:step()

    if self.tty then
        self.tty:poll()
        self.tty:tick()
    else

        if not self.kbd_flag and #self.input_buf > 0 then
            self.kbd_buf  = table.remove(self.input_buf, 1)
            self.kbd_flag = true
        end
    end

    local if_mem   = self.field[self.if_reg]
    local fetch_pc = self.pc
    local ir = if_mem[self.pc]
    self.pc = mask(self.pc + 1)

    local opcode = (ir >> 9) & 7

    if opcode <= 5 then

        local addr = eff_addr(self, ir, fetch_pc)

        if opcode <= 3 then

            local mem = self.field[self.df]

            if opcode == 0 then
                self.ac = self.ac & mem[addr]

            elseif opcode == 1 then
                local s = self.ac + mem[addr]
                self.ac = mask(s)
                if s > MASK12 then self.link = self.link ~ 1 end

            elseif opcode == 2 then
                mem[addr] = mask(mem[addr] + 1)
                if mem[addr] == 0 then self.pc = mask(self.pc + 1) end

            else
                mem[addr] = self.ac; self.ac = 0
            end

        else

            local mem = if_mem

            if opcode == 4 then
                mem[addr] = self.pc; self.pc = mask(addr + 1)
            else
                self.pc = addr
            end

            if self.ib_pending then
                self.if_reg    = self.ib
                self.ib_pending = false
            end
        end

    elseif opcode == 6 then
        exec_iot(self, ir)
    else
        exec_opr(self, ir)
    end

    self.cycles = self.cycles + 1
end

function PDP8:run(limit)
    limit = limit or 10000000
    self.running = true
    while self.running and self.cycles < limit do
        self:step()

        if self.tty and self.tty.halt_requested then
            self.running = false
            self.tty.halt_requested = false
            io.write("\n[Ctrl-C]\n")
        end
    end

    if self.tty and self.tty.flush then self.tty:flush() end

    if self.cycles >= limit then
        io.write("\n[Cycle limit reached]\n")
    end
end

function PDP8:load_tape(filename)
    local f = io.open(filename, "rb")
    if not f then
        return false, "cannot open tape file: " .. filename
    end
    self.ptr_data = f:read("*a")
    f:close()
    self.ptr_pos  = 0
    self.ptr_flag = false
    self.ptr_buf  = 0
    return true
end

function PDP8:load_sim(filename)
    local f = io.open(filename, "r")
    if not f then
        return nil, "cannot open SIM file: " .. filename
    end

    local entry_pc    = nil
    local entry_field = 0

    for line in f:lines() do

        line = line:match("^%s*(.-)%s*$")
        if line ~= "" and line:sub(1, 1) ~= "#" then
            local cmd, rest = line:match("^(%S+)%s+(.*)")
            if cmd == "d" then

                local addr_s, val_s = rest:match("^(%S+)%s+(%S+)")
                if addr_s and val_s then
                    local addr = tonumber(addr_s, 8)
                    local val  = tonumber(val_s, 8)
                    if addr and val then
                        local field      = (addr >> 12) & 7
                        local local_addr = addr & MASK12
                        self.field[field][local_addr] = val & MASK12
                    end
                end
            elseif cmd == "g" then

                local addr_s = rest:match("^(%S+)")
                if addr_s then
                    local addr = tonumber(addr_s, 8)
                    if addr then
                        entry_field = (addr >> 12) & 7
                        entry_pc    = addr & MASK12
                    end
                end
            end
        end
    end

    f:close()

    if entry_pc then
        self.pc     = entry_pc
        self.if_reg = entry_field
        self.ib     = entry_field
        self.df     = entry_field
    end

    return entry_pc, entry_field
end

function PDP8:status()
    if self.if_reg ~= 0 or self.df ~= 0 then
        io.write(string.format(
            "  PC=%o:%04o  AC=%04o  L=%d  IF=%o  DF=%o  SR=%04o  cycles=%d\n",
            self.if_reg, self.pc, self.ac, self.link,
            self.if_reg, self.df, self.sr, self.cycles))
    else
        io.write(string.format("  PC=%04o  AC=%04o  L=%d  SR=%04o  cycles=%d\n",
            self.pc, self.ac, self.link, self.sr, self.cycles))
    end
end

function PDP8:dump(from, to, field)
    field = field or 0
    local mem = self.field[field]
    for a = from, to do
        io.write(string.format("  %04o: %04o\n", a, mem[a & MASK12]))
    end
end

local function oct(s)
    return tonumber(tostring(s), 8)
end

return { PDP8 = PDP8, oct = oct }
