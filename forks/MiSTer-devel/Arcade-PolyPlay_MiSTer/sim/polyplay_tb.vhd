-- Core bench of the Poly Play port (dev only, PORTING_SPEC.md section 3a): PolyPlay.vhd
-- with the Basys 3 memories, ROM files and clocks. Inputs idle, or with PLAY a coin at 160 ms
-- and the button at 280 ms (first game of the menu). Output in the work directory:
--   writes.txt  CPU writes to RAM (M) and ports (I): kind, address, data (hex), time
--   frame.ppm   the last frame, 512 x 256
-- One line per frame: time, CPU enables, NMIs and sound edges so far, light organ bits.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use work.polyplay_roms_pkg.all;

entity polyplay_tb is
    generic (
        FRAMES : natural := 6;
        PLAY   : boolean := false;
        F60    : boolean := false
    );
end polyplay_tb;

architecture sim of polyplay_tb is
    signal clk42      : std_logic := '0';
    signal clk10      : std_logic := '0';
    signal hb, hs, vb, vs : std_logic;
    signal r, g, b    : std_logic_vector(7 downto 0);
    signal al, ar     : std_logic_vector(15 downto 0);
    signal user_out   : std_logic_vector(6 downto 0);
    signal joystick   : std_logic_vector(31 downto 0) := (others => '0');
    signal done       : boolean := false;
    signal ticks, nmis, edges_l, edges_r : natural := 0;
    signal frame60    : std_logic;
begin
    frame60 <= '1' when F60 else '0';

    -- 42 MHz and 10.5 MHz, edges aligned (one MMCM).
    process
    begin
        while not done loop
            clk10 <= '1';
            for i in 0 to 3 loop
                clk42 <= '1';
                wait for 11905 ps;
                clk42 <= '0';
                if i = 1 then
                    clk10 <= '0';
                end if;
                wait for 11905 ps;
            end loop;
        end loop;
        wait;
    end process;

    -- Coin (5) and button (4), 80 ms and 60 ms.
    play_gen : if PLAY generate
        joystick(5) <= '0', '1' after 160 ms, '0' after 240 ms;
        joystick(4) <= '0', '1' after 280 ms, '0' after 340 ms;
    end generate;

    dut : entity work.PolyPlay
    generic map (
        RESET_DELAY => 100,
        CPU_DIV => 17, CPU_FRACT => 11, NMI_DIV => 419999
    )
    port map (
        cpuclk => clk42, vgaclk => clk10, clkLocked => '1', reset_sig => '0',
        joystick_0 => joystick, service_n => '1', frame60 => frame60,
        HBlank => hb, HSync => hs, VBlank => vb, VSync => vs,
        VGA_R => r, VGA_G => g, VGA_B => b,
        clk_audio => clk42, AUDIO_L => al, AUDIO_R => ar,
        LED_USER => open, LED_POWER => open, LED_DISK => open,
        organ => "01", USER_OUT => user_out,
        dn_addr => (others => '0'), dn_data => (others => '0'), dn_wr => '0',
        tno => TNO
    );

    -- CPU writes (start of WR), CPU enables, NMI falling edges.
    process(clk42)
        alias wr_n is << signal .polyplay_tb.dut.cpuWR_n : std_logic >>;
        alias mreq_n is << signal .polyplay_tb.dut.cpuMReq_n : std_logic >>;
        alias addr is << signal .polyplay_tb.dut.cpuAddr : std_logic_vector(15 downto 0) >>;
        alias dout is << signal .polyplay_tb.dut.cpuDataOut : std_logic_vector(7 downto 0) >>;
        alias tick is << signal .polyplay_tb.dut.cpuTick : std_logic >>;
        alias nmi_n is << signal .polyplay_tb.dut.nmi100hz : std_logic >>;
        file f : text open write_mode is "writes.txt";
        variable l : line;
        variable wr_d, nmi_d : std_logic := '1';
        variable al_d, ar_d : std_logic := '0';
    begin
        if rising_edge(clk42) then
            if wr_n = '0' and wr_d = '1' then
                if mreq_n = '0' then
                    write(l, string'("M "));
                    hwrite(l, addr);
                else
                    write(l, string'("I 00"));
                    hwrite(l, addr(7 downto 0));
                end if;
                write(l, string'(" "));
                hwrite(l, dout);
                write(l, string'(" "));
                write(l, now / 1 us);
                writeline(f, l);
            end if;
            wr_d := wr_n;
            if tick = '1' then
                ticks <= ticks + 1;
            end if;
            if nmi_n = '0' and nmi_d = '1' then
                nmis <= nmis + 1;
            end if;
            nmi_d := nmi_n;
            if al(15) /= al_d then
                edges_l <= edges_l + 1;
            end if;
            if ar(15) /= ar_d then
                edges_r <= edges_r + 1;
            end if;
            al_d := al(15);
            ar_d := ar(15);
        end if;
    end process;

    -- Frames: counted at the start of vertical blanking.
    process(clk10)
        file f : text;
        variable l : line;
        variable vb_d : std_logic := '1';
        variable n : natural := 0;
        variable cap : boolean := false;
    begin
        if rising_edge(clk10) then
            if vb_d = '1' and vb = '0' and n = FRAMES - 1 then
                file_open(f, "frame.ppm", write_mode);
                write(l, string'("P3 512 256 255"));
                writeline(f, l);
                cap := true;
            end if;
            if cap and hb = '0' and vb = '0' then
                write(l, to_integer(unsigned(r)));
                write(l, string'(" "));
                write(l, to_integer(unsigned(g)));
                write(l, string'(" "));
                write(l, to_integer(unsigned(b)));
                writeline(f, l);
            end if;
            -- The pipeline registers start at 0: no frame end in the first 100 us.
            if vb_d = '0' and vb = '1' and now > 100 us then
                n := n + 1;
                write(l, string'("frame "));
                write(l, n);
                write(l, string'(" us=") & integer'image(now / 1 us) &
                    " cpu_en=" & integer'image(ticks) & " nmi=" & integer'image(nmis) &
                    " snd=" & integer'image(edges_l) & "/" & integer'image(edges_r) &
                    " organ=");
                write(l, to_bitvector(user_out(2 downto 0)));
                writeline(output, l);
                if n = FRAMES then
                    file_close(f);
                    done <= true;
                end if;
            end if;
            vb_d := vb;
        end if;
    end process;
end sim;
