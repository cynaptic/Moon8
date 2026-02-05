#!/usr/bin/env lua

local pdp8 = require("PDP8")
local TTY  = require("TTY")
local PDP8 = pdp8.PDP8
local o    = pdp8.oct

local function str_to_words(s)
    local w = {}
    for i = 1, #s do w[i] = string.byte(s, i) end
    w[#w + 1] = 0
    return w
end

local function demo_hello()
    print("=== Demo: Hello, World! ===")
    local cpu = PDP8.new()
    local msg = str_to_words("Hello, World!\r\n")

    local prog = {

        { o"0200", o"7300" },
        { o"0201", o"1610" },
        { o"0202", o"7450" },
        { o"0203", o"7402" },
        { o"0204", o"6046" },
        { o"0205", o"2210" },
        { o"0206", o"5200" },

        { o"0210", o"0211" },
    }

    for i, ch in ipairs(msg) do
        prog[#prog + 1] = { o"0211" + i - 1, ch }
    end

    cpu:load(prog)
    cpu.pc = o"0200"
    cpu:run()
    cpu:status()
end

local function demo_count()
    print("\n=== Demo: Count 0 through 7 ===")
    local cpu = PDP8.new()

    cpu:load({

        { o"0020", o"7770" },
        { o"0021", o"0060" },
        { o"0022", 0 },
        { o"0023", 0 },

        { o"0200", o"7300" },
        { o"0201", o"1020" },
        { o"0202", o"3022" },
        { o"0203", o"3023" },
        { o"0204", o"7300" },
        { o"0205", o"1023" },
        { o"0206", o"1021" },
        { o"0207", o"6046" },
        { o"0210", o"2023" },
        { o"0211", o"2022" },
        { o"0212", o"5204" },
        { o"0213", o"7402" },
    })

    cpu.pc = o"0200"
    cpu:run()
    print()
    cpu:status()
end

local function demo_add()
    print("\n=== Demo: Addition  5 + 3 ===")
    local cpu = PDP8.new()

    cpu:load({
        { o"0020", 5 },
        { o"0021", 3 },
        { o"0022", 0 },
        { o"0200", o"7300" },
        { o"0201", o"1020" },
        { o"0202", o"1021" },
        { o"0203", o"3022" },
        { o"0204", o"7402" },
    })

    cpu.pc = o"0200"
    cpu:run()
    local r = cpu:examine(o"0022")
    print(string.format("  RESULT @ 0022 = %04o  (decimal %d)", r, r))
    cpu:status()
end

local function demo_double()
    print("\n=== Demo: Subroutine — double 42 ===")
    local cpu = PDP8.new()

    cpu:load({
        { o"0020", 42 },

        { o"0200", o"7300" },
        { o"0201", o"1020" },
        { o"0202", o"4300" },
        { o"0203", o"3020" },
        { o"0204", o"7402" },

        { o"0300", 0 },
        { o"0301", o"7104" },
        { o"0302", o"5700" },
    })

    cpu.pc = o"0200"
    cpu:run()
    local v = cpu:examine(o"0020")
    print(string.format("  VALUE @ 0020 = %04o  (decimal %d)", v, v))
    cpu:status()
end

local function demo_fib()
    print("\n=== Demo: Fibonacci  fib(10) ===")
    local cpu = PDP8.new()

    cpu:load({

        { o"0020", o"7766" },
        { o"0021", 0 },
        { o"0022", 1 },
        { o"0023", 0 },

        { o"0200", o"7300" },
        { o"0201", o"1021" },
        { o"0202", o"1022" },
        { o"0203", o"3023" },
        { o"0204", o"1022" },
        { o"0205", o"3021" },
        { o"0206", o"1023" },
        { o"0207", o"3022" },
        { o"0210", o"2020" },
        { o"0211", o"5200" },
        { o"0212", o"7402" },
    })

    cpu.pc = o"0200"
    cpu:run()
    local a = cpu:examine(o"0021")
    print(string.format("  fib(10) @ 0021 = %04o  (decimal %d)", a, a))
    cpu:status()
end

local function demo_echo()
    print("\n=== Demo: Echo (pre-loaded input) ===")
    local cpu = PDP8.new()

    cpu:load({
        { o"0200", o"6031" },
        { o"0201", o"5200" },
        { o"0202", o"6036" },
        { o"0203", o"7450" },
        { o"0204", o"7402" },
        { o"0205", o"6046" },
        { o"0206", o"5200" },
    })

    cpu:input("The quick brown fox!\r\n\0")
    cpu.pc = o"0200"
    cpu:run()
    cpu:status()
end

local function demo_tsf_hello()
    print("\n=== Demo: TSF-aware Hello (with output timing) ===")
    local cpu = PDP8.new()
    local tty = TTY.new({ char_delay = 80 })
    cpu:attach_tty(tty)

    local msg = str_to_words("Hello, World!\r\n")
    local prog = {
        { o"0200", o"7300" },
        { o"0201", o"1611" },
        { o"0202", o"7450" },
        { o"0203", o"7402" },
        { o"0204", o"6041" },
        { o"0205", o"5204" },
        { o"0206", o"6046" },
        { o"0207", o"2211" },
        { o"0210", o"5200" },
        { o"0211", o"0212" },
    }
    for i, ch in ipairs(msg) do
        prog[#prog + 1] = { o"0212" + i - 1, ch }
    end

    cpu:load(prog)
    cpu.pc = o"0200"
    cpu:run()
    cpu:status()
end

local function demo_interactive()
    print("\n=== Demo: Interactive Echo (Ctrl-C to quit) ===")
    local cpu = PDP8.new()
    local tty = TTY.new({ interactive = true })
    cpu:attach_tty(tty)

    cpu:load({

        { o"0200", o"6031" },
        { o"0201", o"5200" },
        { o"0202", o"6036" },
        { o"0203", o"6041" },
        { o"0204", o"5203" },
        { o"0205", o"6046" },
        { o"0206", o"5200" },
    })

    cpu.pc = o"0200"
    tty:open()
    local ok, err = pcall(function() cpu:run() end)
    tty:close()
    if not ok then io.write("\n[Error: " .. tostring(err) .. "]\n") end
    print()
    cpu:status()
end

local function monitor()
    local cpu = PDP8.new()
    print("PDP-8 Front Panel Monitor")
    print("Commands:")
    print("  d ADDR [VAL]    deposit / examine (octal)")
    print("  l ADDR V V ...  load words starting at ADDR")
    print("  p ADDR          set PC (octal)")
    print("  s [N]           step N instructions (default 1)")
    print("  g               go (run until HLT)")
    print("  r               show registers")
    print("  m FROM TO       dump memory range (octal)")
    print("  sr VAL          set switch register")
    print("  i TEXT           queue keyboard input")
    print("  reset           reset CPU")
    print("  q               quit")
    print()

    while true do
        io.write("* ")
        io.flush()
        local line = io.read()
        if not line then break end

        local parts = {}
        for w in line:gmatch("%S+") do parts[#parts + 1] = w end
        local cmd = parts[1]
        if not cmd then goto continue end

        if cmd == "q" or cmd == "quit" then
            break

        elseif cmd == "d" then
            local addr = tonumber(parts[2], 8)
            if not addr then print("  usage: d ADDR [VAL]"); goto continue end
            if parts[3] then
                local val = tonumber(parts[3], 8)
                cpu:deposit(addr, val)
                print(string.format("  %04o <- %04o", addr, val))
            else
                print(string.format("  %04o: %04o", addr, cpu:examine(addr)))
            end

        elseif cmd == "l" then
            local addr = tonumber(parts[2], 8)
            if not addr then print("  usage: l ADDR V V ..."); goto continue end
            for i = 3, #parts do
                local val = tonumber(parts[i], 8)
                if val then
                    cpu:deposit(addr, val)
                    addr = addr + 1
                end
            end
            print(string.format("  loaded %d words", #parts - 2))

        elseif cmd == "p" then
            local addr = tonumber(parts[2], 8)
            if addr then cpu.pc = addr & 0xFFF end
            print(string.format("  PC = %04o", cpu.pc))

        elseif cmd == "s" then
            local n = tonumber(parts[2]) or 1
            for _ = 1, n do cpu:step() end
            cpu:status()

        elseif cmd == "g" then
            cpu:run()
            print()
            cpu:status()

        elseif cmd == "r" then
            cpu:status()

        elseif cmd == "m" then
            local a = tonumber(parts[2], 8) or 0
            local b = tonumber(parts[3], 8) or a
            cpu:dump(a, b)

        elseif cmd == "sr" then
            local v = tonumber(parts[2], 8)
            if v then cpu.sr = v & 0xFFF end
            print(string.format("  SR = %04o", cpu.sr))

        elseif cmd == "i" then
            local text = line:match("^%s*i%s+(.*)")
            if text then cpu:input(text) end

        elseif cmd == "reset" then
            cpu = PDP8.new()
            print("  CPU reset.")

        else
            print("  unknown command: " .. cmd)
        end

        ::continue::
    end
end

local demos = {
    hello       = demo_hello,
    count       = demo_count,
    add         = demo_add,
    double      = demo_double,
    fib         = demo_fib,
    echo        = demo_echo,
    tsf         = demo_tsf_hello,
    interactive = demo_interactive,
}

local function run_all()
    demo_hello()
    demo_count()
    demo_add()
    demo_double()
    demo_fib()
    demo_echo()
    demo_tsf_hello()

end

local arg_name = arg and arg[1]

if arg_name == "monitor" then
    monitor()
elseif arg_name and demos[arg_name] then
    demos[arg_name]()
elseif not arg_name or arg_name == "all" then
    run_all()
else
    print("Usage: lua demo.lua [hello|count|add|double|fib|echo|tsf|interactive|all|monitor]")
end
