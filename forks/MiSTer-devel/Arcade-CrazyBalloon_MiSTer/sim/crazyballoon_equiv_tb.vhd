---------------------------------------------------------------------------------
-- Equivalence bench of the Crazy Balloon clock-enable rewrite (dev only,
-- PORTING_SPEC.md section 3a). run.sh compiles the upstream core into library ref.
--
-- Reference: upstream core, ROMs loaded through its download port from image.mem.
-- Device: the Basys 3 copies, ROMs from the .mem files.
-- Compared once per CLK: RGB, syncs, blanks. Audio: the device is up to one CLK late
-- (the reference changes at the falling CLK edge).
-- frame_flip follows the device: its frames from FIRST on, every EVERY, are written as
-- frame_<n>.ppm.
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
library ref;

entity crazyballoon_equiv_tb is
    generic (
        FRAMES : natural := 10;
        FIRST  : natural := 0;
        EVERY  : natural := 1;
        COIN   : natural := 100000; -- frame of the coin, start 1 20 frames later
        DIP0   : boolean := false;  -- sw0 up (test)
        FLIP   : boolean := true
    );
end entity;

architecture sim of crazyballoon_equiv_tb is
    signal clk     : std_logic := '0';
    signal clk_div : unsigned(1 downto 0) := "00";
    signal rst     : std_logic := '1';
    signal dn_addr : std_logic_vector(15 downto 0) := (others => '0');
    signal dn_data : std_logic_vector(7 downto 0) := (others => '0');
    signal dn_wr   : std_logic := '0';
    signal dn_ld   : std_logic := '1';
    signal dip     : std_logic_vector(7 downto 0) := x"87";
    signal in0     : std_logic_vector(7 downto 0) := x"FF";
    signal in1     : std_logic_vector(7 downto 0) := x"3F";
    signal vr, vd  : std_logic_vector(9 downto 0);
    signal ar, ad, ar_d : std_logic_vector(15 downto 0) := (others => '0');
    signal bgr, bgr_f : std_logic_vector(3 downto 0);
    signal hs_f, vs_f, hb_f, vb_f, flip_s : std_logic;
    signal done    : boolean := false;
begin
    clk <= not clk after 50.065 ns when not done;
    clk_div <= clk_div + 1 when rising_edge(clk);
    flip_s <= '1' when FLIP else '0';
    dip(0) <= '0' when DIP0 else '1';

    r : entity ref.CRAZYBALLOON port map (
        O_VIDEO_R => vr(1 downto 0), O_VIDEO_G => vr(3 downto 2), O_VIDEO_B => vr(5 downto 4),
        O_HSYNC => vr(6), O_VSYNC => vr(7), O_HBLANK => vr(8), O_VBLANK => vr(9),
        I_H_OFFSET => "0000", I_V_OFFSET => "0000", O_AUDIO => ar,
        dipsw1 => dip, in0 => in0, in1 => in1,
        dn_addr => dn_addr, dn_data => dn_data, dn_wr => dn_wr, dn_ld => dn_ld,
        RESET => rst, PIX_CLK => clk_div(0), CPU_CLK => clk_div(1), CLK => clk);

    d : entity work.CRAZYBALLOON port map (
        O_VIDEO_R => vd(1 downto 0), O_VIDEO_G => vd(3 downto 2), O_VIDEO_B => vd(5 downto 4),
        O_HSYNC => vd(6), O_VSYNC => vd(7), O_HBLANK => vd(8), O_VBLANK => vd(9),
        I_H_OFFSET => "0000", I_V_OFFSET => "0000", O_AUDIO => ad,
        dipsw1 => dip, in0 => in0, in1 => in1,
        dn_addr => x"0000", dn_data => x"00", dn_wr => '0', dn_ld => '0',
        RESET => rst, PIX_CLK => clk_div(0), CPU_CLK => clk_div(1), CLK => clk);

    bgr <= (vd(5) or vd(3) or vd(1)) & vd(4) & vd(2) & vd(0);
    f : entity work.frame_flip port map (
        clk => clk, ce => clk_div(0), flip => flip_s, rgb_in => bgr,
        hs_in => vd(6), vs_in => vd(7), hblank_in => vd(8), vblank_in => vd(9),
        rgb_out => bgr_f, hs_out => hs_f, vs_out => vs_f, hblank_out => hb_f,
        vblank_out => vb_f);

    load : process
        file h : text open read_mode is "image.mem";
        variable l : line;
        variable b : std_logic_vector(7 downto 0);
        variable a : natural := 0;
    begin
        while not endfile(h) loop
            readline(h, l);
            hread(l, b);
            wait until falling_edge(clk);
            dn_addr <= std_logic_vector(to_unsigned(a, 16));
            dn_data <= b;
            dn_wr <= '1';
            a := a + 1;
        end loop;
        wait until falling_edge(clk);
        dn_wr <= '0';
        dn_ld <= '0';
        for i in 0 to 15 loop
            wait until falling_edge(clk);
        end loop;
        rst <= '0';
        wait;
    end process;

    check : process
        variable frame, px, vdiff, adiff, vdiff_t, adiff_t, n : natural := 0;
        variable amin, amax : integer := 0;
        variable vb_d : std_logic := '1';
        type file_t is file of character;
        file o : text;
        variable open_f : boolean := false;
        variable l : line;
        variable c : natural;
        function lev(c, h : std_logic) return natural is
        begin
            if c /= '1' then return 0; elsif h = '1' then return 255; else return 85; end if;
        end function;
    begin
        wait until falling_edge(clk);
        if rst = '0' then
            n := n + 1;
            if vr /= vd then
                if vdiff_t = 0 then report "first video difference, clock " & integer'image(n); end if;
                vdiff := vdiff + 1; vdiff_t := vdiff_t + 1;
            end if;
            if ad /= ar and ad /= ar_d then
                if adiff_t = 0 then report "first audio difference, clock " & integer'image(n); end if;
                adiff := adiff + 1; adiff_t := adiff_t + 1;
            end if;
            ar_d <= ar;
            if to_integer(signed(ad)) > amax then amax := to_integer(signed(ad)); end if;
            if to_integer(signed(ad)) < amin then amin := to_integer(signed(ad)); end if;
            if clk_div(0) = '1' then
                if vb_f = '0' and vb_d = '1' then
                    px := 0;
                    open_f := frame >= FIRST and (frame - FIRST) mod EVERY = 0;
                    if open_f then
                        file_open(o, "frame_" & integer'image(frame) & ".ppm", write_mode);
                        write(l, string'("P3 256 224 255")); writeline(o, l);
                    end if;
                end if;
                if open_f and vb_f = '0' and hb_f = '0' then
                    if px mod 258 < 256 and px / 258 < 224 then
                        write(l, integer'image(lev(bgr_f(0), bgr_f(3))) & " " &
                            integer'image(lev(bgr_f(1), bgr_f(3))) & " " &
                            integer'image(lev(bgr_f(2), bgr_f(3))));
                        writeline(o, l);
                    end if;
                    px := px + 1;
                end if;
                if vb_f = '1' and vb_d = '0' then
                    if open_f then file_close(o); open_f := false; end if;
                    write(l, "frame " & integer'image(frame) & " px " & integer'image(px) &
                        " video diff " & integer'image(vdiff) & " audio diff " &
                        integer'image(adiff) & " audio " & integer'image(amin) & ".." &
                        integer'image(amax));
                    writeline(output, l);
                    vdiff := 0; adiff := 0; amin := 0; amax := 0;
                    frame := frame + 1;
                    in1 <= x"3F"; in0 <= x"FF";
                    if frame >= COIN and frame < COIN + 6 then in1 <= x"7F"; end if;
                    if frame >= COIN + 20 and frame < COIN + 26 then in1 <= x"2F"; end if;
                    if frame >= COIN + 40 then
                        in0(((frame / 24) mod 4)) <= '0';
                    end if;
                    if frame = FRAMES then
                        write(l, "RESULT clocks " & integer'image(n) & " video diff " &
                            integer'image(vdiff_t) & " audio diff " & integer'image(adiff_t));
                        writeline(output, l);
                        done <= true;
                        wait;
                    end if;
                end if;
                vb_d := vb_f;
            end if;
        end if;
    end process;
end architecture;
