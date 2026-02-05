#!/usr/bin/env lua

local pdp8 = require("PDP8")
local TTY  = require("TTY")
local PDP8 = pdp8.PDP8

local sim_file    = nil
local tape_file   = nil
local interactive = false
local limit       = nil

local i = 1
while i <= #arg do
    local a = arg[i]
    if a == "--tape" then
        i = i + 1
        tape_file = arg[i]
    elseif a == "--interactive" then
        interactive = true
    elseif a == "--limit" then
        i = i + 1
        limit = tonumber(arg[i])
    elseif a:sub(1, 1) ~= "-" then
        sim_file = a
    else
        io.stderr:write("Unknown option: " .. a .. "\n")
        os.exit(1)
    end
    i = i + 1
end

if not sim_file then
    io.stderr:write("Usage: lua run_sim.lua <file.sim> [--tape <file>] [--interactive]\n")
    os.exit(1)
end

local cpu = PDP8.new()

local entry_pc, entry_field = cpu:load_sim(sim_file)
if not entry_pc then
    io.stderr:write("Error: " .. tostring(entry_field) .. "\n")
    os.exit(1)
end

io.write(string.format("[Loaded %s — entry at %o:%04o]\n",
    sim_file, entry_field, entry_pc))

if tape_file then
    local ok, err = cpu:load_tape(tape_file)
    if not ok then
        io.stderr:write("Error: " .. err .. "\n")
        os.exit(1)
    end
    io.write(string.format("[Tape loaded: %s (%d bytes)]\n",
        tape_file, #cpu.ptr_data))
end

local tty = TTY.new({ interactive = interactive })
cpu:attach_tty(tty)

if not interactive then
    local input = io.read("*a")
    if input and #input > 0 then
        input = input:gsub("\n", "\r")
        tty:queue(input)
    end
end

if not limit then
    limit = interactive and 1e12 or 1e8
end

if interactive then
    tty:open()
end

local ok, err = pcall(function()
    cpu:run(limit)
end)

if interactive then
    tty:close()
end

if not ok then
    io.write("\n[Error: " .. tostring(err) .. "]\n")
end

io.write("\n[Halted]\n")
cpu:status()
