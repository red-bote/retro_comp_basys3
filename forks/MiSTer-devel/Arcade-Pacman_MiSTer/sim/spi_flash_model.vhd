-- SPI flash model for the hiscore_flash simulation (dev only, not part of the fork),
-- single SPI, mode 0.
-- Commands: READ 0x03, WRITE ENABLE 0x06, READ STATUS 0x05, SECTOR ERASE 0x20
-- (4 KB), PAGE PROGRAM 0x02 (page wrap, AND with the old data). Erase and program
-- set WIP for ERASE_T / PROG_T. Erase or program outside [BASE, BASE + SIZE) or
-- without WRITE ENABLE fails the simulation. Reads outside the array give 0xFF.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity spi_flash_model is
generic(
    BASE    : natural := 16#3E0000#;
    SIZE    : natural := 16#2000#;
    ERASE_T : time := 50 us;
    PROG_T  : time := 20 us
);
port(
    sck      : in  std_logic;
    cs_n     : in  std_logic;
    di       : in  std_logic;
    do       : out std_logic;
    busy     : out std_logic;
    erases   : out natural;
    programs : out natural
);
end spi_flash_model;

architecture sim of spi_flash_model is
    type mem_t is array(0 to SIZE - 1) of std_logic_vector(7 downto 0);
    shared variable mem : mem_t := (others => x"FF");
    signal busy_s : std_logic := '0';
begin
    busy <= busy_s;

    process
        variable active : boolean := false;
        variable sr     : std_logic_vector(7 downto 0);
        variable bitc   : natural;
        variable byten  : natural;
        variable cmd    : std_logic_vector(7 downto 0);
        variable addr   : natural;
        variable ob     : std_logic_vector(7 downto 0) := x"FF";
        variable obit   : natural;
        variable wel    : boolean := false;
        variable pbuf   : mem_t;
        variable pcnt   : natural;
        variable n_er   : natural := 0;
        variable n_pp   : natural := 0;
        variable a      : natural;

        impure function rd(x : natural) return std_logic_vector is
        begin
            if x >= BASE and x < BASE + SIZE then
                return mem(x - BASE);
            end if;
            return x"FF";
        end function;

        procedure check_range(x : natural; what : string) is
        begin
            assert x >= BASE and x < BASE + SIZE
                report "flash model: " & what & " outside the high score region"
                severity failure;
        end procedure;

        impure function status return std_logic_vector is
            variable s : std_logic_vector(7 downto 0) := x"00";
        begin
            s(0) := busy_s;
            if wel then s(1) := '1'; end if;
            return s;
        end function;
    begin
        wait on sck, cs_n;

        if cs_n = '1' then
            if active then
                -- Command end.
                active := false;
                if cmd = x"06" and byten >= 1 and busy_s = '0' then
                    wel := true;
                elsif cmd = x"20" and byten = 4 then
                    assert wel report "flash model: erase without WREN" severity failure;
                    assert busy_s = '0' report "flash model: erase while busy"
                        severity failure;
                    check_range(addr, "erase");
                    a := (addr - BASE) - (addr - BASE) mod 4096;
                    for i in 0 to 4095 loop
                        mem(a + i) := x"FF";
                    end loop;
                    wel  := false;
                    n_er := n_er + 1;
                    erases <= n_er;
                    busy_s <= '1', '0' after ERASE_T;
                elsif cmd = x"02" and byten > 4 then
                    assert wel report "flash model: program without WREN"
                        severity failure;
                    assert busy_s = '0' report "flash model: program while busy"
                        severity failure;
                    check_range(addr, "program");
                    for i in 0 to pcnt - 1 loop
                        a := addr - addr mod 256 + (addr + i) mod 256 - BASE;
                        mem(a) := mem(a) and pbuf(i);
                    end loop;
                    wel  := false;
                    n_pp := n_pp + 1;
                    programs <= n_pp;
                    busy_s <= '1', '0' after PROG_T;
                end if;
            end if;
            do <= 'Z';

        elsif not active then
            -- Command start.
            active := true;
            bitc   := 0;
            byten  := 0;
            obit   := 0;
            pcnt   := 0;
            addr   := 0;
            ob     := x"FF";
            cmd    := x"00";

        elsif rising_edge(sck) then
            sr   := sr(6 downto 0) & di;
            bitc := bitc + 1;
            if bitc = 8 then
                bitc := 0;
                obit := 0;
                if byten = 0 then
                    cmd := sr;
                    if busy_s = '1' and cmd /= x"05" then
                        report "flash model: command while busy" severity failure;
                    end if;
                    if cmd = x"05" then
                        ob := status;
                    end if;
                elsif byten <= 3 then
                    addr := addr * 256 + to_integer(unsigned(sr));
                    if byten = 3 and cmd = x"03" then
                        ob   := rd(addr);
                        addr := addr + 1;
                    end if;
                else
                    if cmd = x"03" then
                        ob   := rd(addr);
                        addr := addr + 1;
                    elsif cmd = x"02" and pcnt < 256 then
                        pbuf(pcnt) := sr;
                        pcnt := pcnt + 1;
                    end if;
                end if;
                if cmd = x"05" then
                    ob := status;
                end if;
                byten := byten + 1;
            end if;

        elsif falling_edge(sck) then
            if (cmd = x"03" and byten >= 4) or (cmd = x"05" and byten >= 1) then
                do   <= ob(7 - obit) after 2 ns;
                obit := (obit + 1) mod 8;
            end if;
        end if;
    end process;
end sim;
