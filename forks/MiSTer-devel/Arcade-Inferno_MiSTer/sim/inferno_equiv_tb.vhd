---------------------------------------------------------------------------------
-- Equivalence of the Basys 3 copies (clock enables, ROM files) and the upstream core
---------------------------------------------------------------------------------
--
-- 12/30/2026: initial Basys 3 release by Red~Bote
--
---------------------------------------------------------------------------------
-- License: MIT
---------------------------------------------------------------------------------
--
-- ref: upstream rtl/williams2.vhd in library ref, ROMs loaded through the MiSTer
-- download port. dut: williams2_vivado.vhd in library work, ROMs from the .mem files.
-- Both get the same clock, reset and inputs. The outputs are compared on every falling
-- clock edge after the reset, the first differences are reported. COIN: frame of the coin
-- press (10 frames later the start button). PICT: frame written to picture.txt (dut, one
-- line per picture line, three octal digits R, G, B per pixel, intensity not applied).
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;
library ref;

entity inferno_equiv_tb is
generic(
    FRAMES : integer := 4;
    COIN   : integer := 100000;
    PICT   : integer := 100000;
    IMAGE  : string  := "image.mem"
);
end inferno_equiv_tb;

architecture sim of inferno_equiv_tb is

    constant IMAGE_LEN : integer := 16#22200#;

    signal clk       : std_logic := '0';
    signal reset     : std_logic := '1';
    signal done      : boolean := false;
    signal loaded    : boolean := false;
    signal frame     : integer := 0;
    signal btn_coin  : std_logic := '0';
    signal btn_start : std_logic := '0';
    signal btn_fire  : std_logic := '0';
    signal run_1     : std_logic_vector(3 downto 0) := "0000";
    signal dn_addr   : std_logic_vector(17 downto 0) := (others => '0');
    signal dn_data   : std_logic_vector(7 downto 0) := x"00";
    signal dn_wr     : std_logic := '0';
    -- r, g, b, i, hblank, vblank, hs, vs, audio, seven segment, sound CPU address
    type out_t is record
        rgbi  : std_logic_vector(15 downto 0);
        sync  : std_logic_vector(3 downto 0);
        audio : std_logic_vector(7 downto 0);
        seg   : std_logic_vector(7 downto 0);
        dbg   : std_logic_vector(31 downto 0);
    end record;
    signal o_ref, o_dut : out_t;

begin

    clk <= not clk after 41.667 ns when not done else '0';

    u_ref : entity ref.williams2
    port map (
        clock_12 => clk, reset => reset,
        pause_cpu => '0', nvram_addr => (others => '0'), nvram_data_out => open,
        rom_addr => open, rom_do => x"00", rom_rd => open,
        dn_addr => dn_addr, dn_data => dn_data, dn_wr => dn_wr,
        dn_index => x"00",
        video_r => o_ref.rgbi(15 downto 12), video_g => o_ref.rgbi(11 downto 8),
        video_b => o_ref.rgbi(7 downto 4), video_i => o_ref.rgbi(3 downto 0),
        video_hblank => o_ref.sync(3), video_vblank => o_ref.sync(2),
        video_hs => o_ref.sync(1), video_vs => o_ref.sync(0),
        audio_out => o_ref.audio,
        btn_auto_up => '0', btn_advance => '0', btn_high_score_reset => '0',
        btn_coin => btn_coin, btn_start_2 => '0', btn_start_1 => btn_start,
        btn_run_1 => run_1, btn_aim_1 => run_1, btn_trigger_1 => btn_fire,
        btn_run_2 => "0000", btn_aim_2 => "0000", btn_trigger_2 => '0',
        sw_coktail_table => '0',
        seven_seg => o_ref.seg, dbg_out => o_ref.dbg
    );

    u_dut : entity work.williams2
    port map (
        clock_12 => clk, reset => reset,
        pause_cpu => '0', nvram_addr => (others => '0'), nvram_data_out => open,
        rom_addr => open, rom_do => x"00", rom_rd => open,
        video_r => o_dut.rgbi(15 downto 12), video_g => o_dut.rgbi(11 downto 8),
        video_b => o_dut.rgbi(7 downto 4), video_i => o_dut.rgbi(3 downto 0),
        video_hblank => o_dut.sync(3), video_vblank => o_dut.sync(2),
        video_hs => o_dut.sync(1), video_vs => o_dut.sync(0),
        audio_out => o_dut.audio,
        btn_auto_up => '0', btn_advance => '0', btn_high_score_reset => '0',
        btn_coin => btn_coin, btn_start_2 => '0', btn_start_1 => btn_start,
        btn_run_1 => run_1, btn_aim_1 => run_1, btn_trigger_1 => btn_fire,
        btn_run_2 => "0000", btn_aim_2 => "0000", btn_trigger_2 => '0',
        sw_coktail_table => '0',
        seven_seg => o_dut.seg, dbg_out => o_dut.dbg
    );

    -- Download into the reference, then reset release.
    process
        file f     : text;
        variable l : line;
        variable b : std_logic_vector(7 downto 0);
    begin
        file_open(f, IMAGE, read_mode);
        for i in 0 to IMAGE_LEN - 1 loop
            readline(f, l);
            hread(l, b);
            wait until falling_edge(clk);
            dn_addr <= std_logic_vector(to_unsigned(i, 18));
            dn_data <= b;
            dn_wr   <= '1';
        end loop;
        wait until falling_edge(clk);
        dn_wr <= '0';
        for i in 0 to 99 loop
            wait until falling_edge(clk);
        end loop;
        reset  <= '0';
        loaded <= true;
        wait;
    end process;

    btn_coin  <= '1' when frame >= COIN and frame < COIN + 4 else '0';
    btn_start <= '1' when frame >= COIN + 10 and frame < COIN + 14 else '0';
    btn_fire  <= '1' when frame >= COIN + 20 and (frame / 4) mod 2 = 0 else '0';
    run_1     <= "0001" when btn_fire = '1' else "0000";

    process
        file f       : text;
        variable l   : line;
        variable n   : integer := 0;
        variable hb  : std_logic := '1';
        variable d   : integer;
    begin
        wait until loaded and frame = PICT;
        file_open(f, "picture.txt", write_mode);
        while frame = PICT loop
            wait until falling_edge(clk);
            if o_dut.sync(3 downto 2) = "00" then
                n := n + 1;
                if n mod 2 = 0 then
                    for i in 2 downto 0 loop
                        d := to_integer(unsigned(o_dut.rgbi(4 * i + 7 downto 4 * i + 5)));
                        write(l, integer'image(d));
                    end loop;
                end if;
            elsif hb = '0' and n > 0 then
                writeline(f, l);
                n := 0;
            end if;
            hb := o_dut.sync(3);
        end loop;
        file_close(f);
        wait;
    end process;

    process
        variable vb                       : std_logic := '1';
        variable n_rgb, n_sync, n_au, n_seg, n_dbg : integer := 0;
        variable n_u, lit, au_chg, pc_chg : integer := 0;
        variable last_au                  : std_logic_vector(7 downto 0) := x"00";
        variable last_pc                  : std_logic_vector(15 downto 0) := x"0000";
        variable l                        : line;

        procedure note(name : string) is
        begin
            write(l, string'("diff ") & name & string'(" frame ") & integer'image(frame) &
                  string'(" at ") & time'image(now));
            writeline(output, l);
        end procedure;
    begin
        wait until loaded;
        while frame < FRAMES loop
            wait until falling_edge(clk);
            if o_ref.rgbi /= o_dut.rgbi then
                n_rgb := n_rgb + 1;
                if n_rgb < 6 then note("rgbi"); end if;
            end if;
            if o_ref.sync /= o_dut.sync then
                n_sync := n_sync + 1;
                if n_sync < 6 then note("sync"); end if;
            end if;
            if o_ref.audio /= o_dut.audio then
                n_au := n_au + 1;
                if n_au < 6 then note("audio"); end if;
            end if;
            if o_ref.seg /= o_dut.seg then
                n_seg := n_seg + 1;
                if n_seg < 6 then note("seg"); end if;
            end if;
            if o_ref.dbg(15 downto 0) /= o_dut.dbg(15 downto 0) then
                n_dbg := n_dbg + 1;
                if n_dbg < 6 then note("sound cpu address"); end if;
            end if;
            if is_x(o_ref.rgbi) then
                n_u := n_u + 1;
            elsif o_ref.sync(3 downto 2) = "00" and o_ref.rgbi(15 downto 4) /= x"000" then
                lit := lit + 1;
            end if;
            if o_ref.audio /= last_au then au_chg := au_chg + 1; end if;
            last_au := o_ref.audio;
            if o_ref.dbg(15 downto 0) /= last_pc then pc_chg := pc_chg + 1; end if;
            last_pc := o_ref.dbg(15 downto 0);
            if vb = '0' and o_ref.sync(2) = '1' then
                write(l, string'("frame ") & integer'image(frame) &
                      string'(" lit ") & integer'image(lit) &
                      string'(" undefined ") & integer'image(n_u) &
                      string'(" audio changes ") & integer'image(au_chg) &
                      string'(" sound cpu ") & integer'image(pc_chg) &
                      string'(" diffs ") & integer'image(n_rgb) & string'(" ") &
                      integer'image(n_sync) & string'(" ") & integer'image(n_au) &
                      string'(" ") & integer'image(n_seg) & string'(" ") &
                      integer'image(n_dbg));
                writeline(output, l);
                lit := 0; n_u := 0; au_chg := 0; pc_chg := 0;
                frame <= frame + 1;
            end if;
            vb := o_ref.sync(2);
            wait for 0 ns;
        end loop;
        write(l, string'("RESULT diffs rgbi ") & integer'image(n_rgb) &
              string'(" sync ") & integer'image(n_sync) & string'(" audio ") &
              integer'image(n_au) & string'(" seg ") & integer'image(n_seg) &
              string'(" sound cpu ") & integer'image(n_dbg));
        writeline(output, l);
        done <= true;
        wait;
    end process;

end sim;
