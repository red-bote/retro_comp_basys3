---------------------------------------------------------------------------------
-- Test bench of scandoubler_vga (dev only, not part of the fork).
-- Source model: Pac-Man timing, 384 x 264 pixels at clk_sys / 4, hsync high for 32
-- pixels from pixel 0, vsync high for 8 lines from line 0, RGB = pattern of the pixel
-- coordinates. clk_sys / clk_vid periods in the exact ratio 25:24.
-- Checks after lock (frames 2 and 3): line 800 and frame 528 output clocks / lines,
-- sync widths 96 clocks / 2 lines, every active pixel equal to the source pixel it
-- shows, black outside the active area. Prints "tb: passed" or the first errors.
--
-- Run: xvlog scandoubler_vga.v; xvhdl --2008 scandoubler_vga_tb.vhd;
--      xelab scandoubler_vga_tb; xsim scandoubler_vga_tb -R
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity scandoubler_vga_tb is
end scandoubler_vga_tb;

architecture sim of scandoubler_vga_tb is

    constant T_SYS : time := 25 * 1628 ps; -- 24.570 MHz
    constant T_VID : time := 24 * 1628 ps; -- 25.594 MHz
    constant H_START : natural := 18;
    -- source pixel (from the hsync rising edge) shown at window pixel 0: H_START + H_OFF
    constant H_OFF : natural := 33;
    constant V_START : natural := 16;

    signal clk_sys : std_logic := '0';
    signal clk_vid : std_logic := '0';
    signal div : natural range 0 to 3 := 0;
    signal pix_ce : std_logic := '0';
    signal sx : natural range 0 to 383 := 300;
    signal sy : natural range 0 to 263 := 100;
    signal hs, vs : std_logic := '0';
    signal rgb : std_logic_vector(7 downto 0) := (others => '0');
    signal r, g, b : std_logic_vector(5 downto 0);
    signal r_in, g_in, b_in : std_logic_vector(5 downto 0);
    signal hs_out, vs_out : std_logic;
    signal done : boolean := false;

    function pattern(x, y : natural) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned((x + 3 * y) mod 256, 8));
    end function;

begin

    clk_sys <= not clk_sys after T_SYS / 2 when not done;
    clk_vid <= not clk_vid after T_VID / 2 when not done;

    -- source: registered on the pixel enable clock, as the core
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            div <= (div + 1) mod 4;
            if div = 3 then
                pix_ce <= '1';
            else
                pix_ce <= '0';
            end if;
            if pix_ce = '1' then
                if sx = 383 then
                    sx <= 0;
                    sy <= (sy + 1) mod 264;
                    if (sy + 1) mod 264 < 8 then vs <= '1'; else vs <= '0'; end if;
                    hs <= '1';
                    rgb <= pattern(0, (sy + 1) mod 264);
                else
                    sx <= sx + 1;
                    if sx + 1 < 32 then hs <= '1'; else hs <= '0'; end if;
                    rgb <= pattern(sx + 1, sy);
                end if;
            end if;
        end if;
    end process;

    r_in <= rgb(7 downto 5) & rgb(7 downto 5);
    g_in <= rgb(4 downto 2) & rgb(4 downto 2);
    b_in <= rgb(1 downto 0) & rgb(1 downto 0) & rgb(1 downto 0);

    dut : entity work.scandoubler_vga
    generic map (
        H_START => H_START,
        V_START => V_START
    )
    port map (
        clk_sys => clk_sys,
        clk_vid => clk_vid,
        scanlines => "00",
        hs_in => hs,
        vs_in => vs,
        r_in => r_in,
        g_in => g_in,
        b_in => b_in,
        r_out => r,
        g_out => g,
        b_out => b,
        hs_out => hs_out,
        vs_out => vs_out
    );

    -- checker: output position from the sync edges
    process(clk_vid)
        variable h, v, frame, errors, lines_seen : integer := -1;
        variable hs_d, vs_d : std_logic := '1';
        variable hs_low, vs_low : integer := 0;
        variable got, want : std_logic_vector(7 downto 0);
        variable checked : integer := 0;

        procedure fail(msg : string) is
        begin
            errors := errors + 1;
            if errors <= 10 then
                report "tb: frame " & integer'image(frame) & " line " & integer'image(v) &
                    " clock " & integer'image(h) & ": " & msg severity error;
            end if;
        end procedure;
    begin
        if rising_edge(clk_vid) then
            if errors < 0 then errors := 0; end if;
            -- line start: hs falling edge
            if hs_out = '0' and hs_d = '1' then
                if frame >= 2 and h /= 799 then
                    fail("line length " & integer'image(h + 1));
                end if;
                h := 0;
                if vs_out = '0' and vs_d = '1' then
                    if frame >= 2 and v /= 527 then
                        fail("frame length " & integer'image(v + 1));
                    end if;
                    v := 0;
                    frame := frame + 1;
                elsif v >= 0 then
                    v := v + 1;
                end if;
                vs_d := vs_out;
                if frame >= 2 and v = 2 and vs_out = '0' then
                    fail("vsync longer than 2 lines");
                end if;
                if frame >= 2 and v = 1 and vs_out = '1' then
                    fail("vsync shorter than 2 lines");
                end if;
            elsif h >= 0 then
                h := h + 1;
            end if;
            hs_d := hs_out;

            if frame >= 2 and h >= 0 and v >= 0 then
                if h = 96 and hs_out = '0' then fail("hsync longer than 96"); end if;
                if h = 95 and hs_out = '1' then fail("hsync shorter than 96"); end if;
                got := r(5 downto 3) & g(5 downto 3) & b(5 downto 4);
                if h >= 144 and h < 784 and v >= 35 and v < 515 then
                    want := pattern(H_START + H_OFF + (h - 144) / 2, V_START + (v - 35) / 2);
                    checked := checked + 1;
                else
                    want := (others => '0');
                end if;
                if got /= want then
                    fail("pixel " & integer'image(to_integer(unsigned(got))) & " want " &
                        integer'image(to_integer(unsigned(want))));
                end if;
            end if;

            if frame = 4 then
                if errors = 0 and checked = 2 * 640 * 480 then
                    report "tb: passed (" & integer'image(checked) & " pixels)" severity note;
                else
                    report "tb: failed, " & integer'image(errors) & " errors, " &
                        integer'image(checked) & " pixels checked" severity error;
                end if;
                done <= true;
            end if;
        end if;
    end process;

end sim;
