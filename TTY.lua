local TTY = {}
TTY.__index = TTY

local MASK12 = 0xFFF

function TTY.new(opts)
    opts = opts or {}
    local self = setmetatable({}, TTY)

    self.interactive = opts.interactive or false
    self.char_delay  = opts.char_delay  or 0

    self.kbd_flag    = false
    self.kbd_buf     = 0
    self.input_queue = {}

    self.tty_flag    = true
    self.out_char    = 0
    self.out_timer   = 0

    self.saved_stty    = nil
    self.raw_active    = false

    self.poll_interval = 0.005
    self.last_poll     = 0

    self.halt_requested = false

    return self
end

function TTY:open()
    if not self.interactive then return true end

    local p = io.popen("stty -g 2>/dev/null", "r")
    if p then
        self.saved_stty = p:read("*l")
        p:close()
    end

    local ok = os.execute("stty -icanon -echo -isig min 0 time 0 2>/dev/null")
    self.raw_active = (ok == true or ok == 0)
    return self.raw_active
end

function TTY:close()
    if self.saved_stty then
        os.execute("stty " .. self.saved_stty .. " 2>/dev/null")
        self.saved_stty = nil
        self.raw_active = false
    end
end

function TTY:queue(text)
    for i = 1, #text do
        self.input_queue[#self.input_queue + 1] = string.byte(text, i)
    end
end

function TTY:try_read()
    if not self.raw_active then return nil end

    local now = os.clock()
    if now - self.last_poll < self.poll_interval then return nil end
    self.last_poll = now

    local f = io.open("/dev/tty", "rb")
    if not f then return nil end
    f:setvbuf("no")
    local ch = f:read(1)
    f:close()
    if ch then return string.byte(ch) end
    return nil
end

function TTY:poll()
    if self.kbd_flag then return end

    if #self.input_queue > 0 then
        self.kbd_buf  = table.remove(self.input_queue, 1)
        self.kbd_flag = true
        return
    end

    if self.interactive then
        local byte = self:try_read()
        if byte then
            if byte == 3 then
                self.halt_requested = true
                return
            end
            self.kbd_buf  = byte
            self.kbd_flag = true
        end
    end
end

function TTY:tick()
    if self.out_timer > 0 then
        self.out_timer = self.out_timer - 1
        if self.out_timer == 0 then
            io.write(string.char(self.out_char & 0x7F))
            io.flush()
            self.tty_flag = true
        end
    end
end

function TTY:flush()
    if self.out_timer > 0 then
        io.write(string.char(self.out_char & 0x7F))
        io.flush()
        self.tty_flag  = true
        self.out_timer = 0
    end
end

function TTY:handle_kbd(cpu, func)

    if (func & 1) ~= 0 then
        if self.kbd_flag then cpu.pc = (cpu.pc + 1) & MASK12 end
    end

    if (func & 2) ~= 0 then
        cpu.ac = 0
        self.kbd_flag = false
    end

    if (func & 4) ~= 0 then
        cpu.ac = cpu.ac | self.kbd_buf
    end
end

function TTY:handle_tty(cpu, func)

    if (func & 1) ~= 0 then
        if self.tty_flag then cpu.pc = (cpu.pc + 1) & MASK12 end
    end

    if (func & 2) ~= 0 then
        self.tty_flag = false
    end

    if (func & 4) ~= 0 then
        if self.char_delay > 0 then

            self.out_char  = cpu.ac
            self.out_timer = self.char_delay
        else

            io.write(string.char(cpu.ac & 0x7F))
            io.flush()
            self.tty_flag = true
        end
    end
end

return TTY
