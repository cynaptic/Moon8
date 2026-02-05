Moon8 — PDP-8/E Emulator in Lua
================================

A PDP-8/E minicomputer emulator written in pure Lua, with extended
memory (32K, 8 fields), ASR-33 teletype simulation, paper tape
reader, and .SIM file loader. Designed to run Holy8 compiler output
natively without requiring SIMH.

Requirements
------------
- Lua 5.3+ (for native bitwise operators)

Files
-----
  PDP8.lua       CPU emulator — PDP-8/E with KM8-E memory extension
  TTY.lua        ASR-33 teletype device (keyboard + printer)
  RunSim.lua     Standalone runner for .SIM files
  Demo.lua       Demonstration programs and front-panel monitor

Quick Start
-----------
Run built-in demos:

    lua Demo.lua all

Run the front-panel monitor:

    lua Demo.lua monitor

Run a .SIM file (e.g. Holy8's HolyMon):

    lua RunSim.lua ../Documents/Holy8/Monitor/OS.SIM --interactive

Run with a paper tape attached:

    lua RunSim.lua program.sim --tape data.tape --interactive

RunSim.lua Options
------------------
  <file.sim>         .SIM file to load (required)
  --interactive      Enable raw terminal input (Ctrl-C to halt)
  --tape <file>      Attach binary file as paper tape reader
  --limit <n>        Set CPU cycle limit

CPU Features
------------
  12-bit word, 4K words per field, 8 fields (32K total)
  Accumulator (AC), Link register (L), Program Counter (PC)

  Opcodes 0-5:  AND, TAD, ISZ, DCA, JMS, JMP
  Opcode 6:     IOT (I/O transfer)
  Opcode 7:     OPR (micro-coded operate, groups 1/2/3)

  Group 1:  CLA CLL CMA CML IAC RAR RAL RTR RTL BSW
  Group 2:  SMA SZA SNL SPA SNA SZL OSR HLT

Memory Extension (KM8-E)
-------------------------
  CDF N    (62N1)  Change data field to N (0-7)
  CIF N    (62N2)  Change instruction field to N (deferred)
  CDF CIF  (62N3)  Change both fields
  RDF      (6214)  Read data field into AC
  RIF      (6224)  Read instruction field into AC
  RIB      (6234)  Read save field into AC
  RMF      (6244)  Restore memory fields

  Data-referencing instructions (AND, TAD, ISZ, DCA) use the
  data field. JMP and JMS use the instruction field. CIF takes
  effect on the next JMP or JMS.

I/O Devices
-----------
  Device 03 — Keyboard (KSF, KCC, KRS, KRB)
  Device 04 — Teleprinter (TSF, TCF, TPC, TLS)
  Device 01 — Paper tape reader (RSF, RRB, RFC)

  When a TTY object is attached, devices 03/04 are delegated
  to the TTY for proper timing and interactive terminal support.

.SIM File Format
----------------
Text file with one command per line:

  d ADDR VALUE    Deposit VALUE at ADDR (both octal)
  g ADDR          Set entry point (octal)

Address bits 15-12 encode the field number (0-7), bits 11-0
encode the 12-bit address within that field. Example:

  d 10200 7300    Field 1, address 0200, value 7300
  d  0200 5442    Field 0, address 0200, value 5442
  g  7331         Start execution at field 0, address 7331

Demo Programs
-------------
  hello        Hello, World! with indirect addressing
  count        Count 0-7 with ISZ loop
  add          Addition (5 + 3)
  double       Subroutine call (double 42 via RAL)
  fib          Fibonacci fib(10) = 55
  echo         Echo keyboard input (buffered)
  tsf          TSF-aware Hello with output timing
  interactive  Live keyboard echo (Ctrl-C to quit)
  all          Run all non-interactive demos

Front-Panel Monitor
-------------------
  d ADDR [VAL]      Examine or deposit (octal)
  l ADDR V V ...    Load words starting at ADDR
  p ADDR            Set program counter
  s [N]             Step N instructions
  g                 Go (run until HLT)
  r                 Show registers
  m FROM TO         Dump memory range
  sr VAL            Set switch register
  i TEXT             Queue keyboard input
  reset             Reset CPU
  q                 Quit

Lua API
-------
  PDP8.new()              Create a new CPU instance
  cpu:deposit(addr, val)  Write to field 0
  cpu:examine(addr)       Read from field 0
  cpu:deposit_field(f, addr, val)   Write to field f
  cpu:examine_field(f, addr)        Read from field f
  cpu:load(program)       Load {addr, val} pairs into field 0
  cpu:load_sim(filename)  Load .SIM file, returns entry PC, field
  cpu:load_tape(filename) Load binary file as paper tape
  cpu:input(text)         Queue keyboard input (built-in mode)
  cpu:attach_tty(tty)     Attach TTY device for full simulation
  cpu:step()              Execute one instruction
  cpu:run(limit)          Run until HLT or cycle limit
  cpu:status()            Print registers
  cpu:dump(from, to, field)  Dump memory range
