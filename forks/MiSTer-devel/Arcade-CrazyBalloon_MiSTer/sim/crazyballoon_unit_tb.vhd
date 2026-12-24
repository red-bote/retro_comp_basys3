---------------------------------------------------------------------------------
-- Module bench of the Crazy Balloon clock-enable rewrite (dev only, PORTING_SPEC.md
-- section 3a). Video and audio modules, upstream (library ref) against the Basys 3
-- copies, with pseudo-random registers: balloon position, picture and colour, collision
-- clear, flip, characters, tone, sound enables. Reaches in seconds what the game shows
-- after minutes of simulation. balloon_ref.pbm, balloon_dut.pbm: lit pixels of frame 1,
-- with the balloon alone at a fixed position.
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
library ref;

entity crazyballoon_unit_tb is
    generic (
        FRAMES : natural := 40
    );
end entity;

architecture sim of crazyballoon_unit_tb is
    signal clk     : std_logic := '0';
    signal clk_div : unsigned(1 downto 0) := "00";
    signal hcnt, vcnt : unsigned(8 downto 0) := (others => '0');
    signal dn_addr : std_logic_vector(15 downto 0) := x"4000";
    signal dn_data : std_logic_vector(7 downto 0) := (others => '0');
    signal dn_wr   : std_logic := '0';
    signal dn_ld   : std_logic := '1';
    signal run     : std_logic := '0';
    signal rnd     : std_logic_vector(31 downto 0) := x"1ACE1357";
    signal chr, sh, sv, tone : std_logic_vector(7 downto 0) := (others => '0');
    signal col, sc, si : std_logic_vector(3 downto 0) := (others => '1');
    signal clr, flip : std_logic := '0';
    signal snd     : std_logic_vector(4 downto 0) := (others => '0');
    signal ce5     : std_logic;
    signal cr, cd  : std_logic_vector(11 downto 0);
    signal ar, ad  : std_logic_vector(9 downto 0);
    signal pr, pd  : std_logic_vector(5 downto 0);
    signal sr, sd, sr_d : std_logic_vector(15 downto 0) := (others => '0');
    signal frame   : natural := 0;
    signal done    : boolean := false;
begin
    clk <= not clk after 50.065 ns when not done;
    ce5 <= '1' when clk_div(0) = '1' and hcnt(5 downto 0) = "011111" else '0';

    process(clk)
        variable r : std_logic_vector(31 downto 0);
    begin
        if rising_edge(clk) then
            clk_div <= clk_div + 1;
            r := rnd(30 downto 0) & (rnd(31) xor rnd(21) xor rnd(1) xor rnd(0));
            rnd <= r;
            if clk_div(0) = '1' and run = '1' then
                hcnt <= hcnt + 1;
                if hcnt = 511 then hcnt <= to_unsigned(192, 9); end if;
                if hcnt = 208 then
                    vcnt <= vcnt + 1;
                    if vcnt = 511 then vcnt <= to_unsigned(248, 9); frame <= frame + 1; end if;
                end if;
            end if;
            -- registers written by the CPU: at its rising edge
            if clk_div = "01" and run = '1' then
                clr <= '0';
                if vcnt = 300 and hcnt = 300 then clr <= '1'; end if;
                if frame < 2 then
                    sh <= x"60"; sv <= x"70"; sc <= x"F"; si <= x"0";
                elsif vcnt = 260 and hcnt > 480 then
                    sh <= r(7 downto 0); sv <= r(15 downto 8);
                    sc <= r(19 downto 16); si <= r(23 downto 20); flip <= r(24);
                end if;
                if hcnt > 500 and r(12 downto 8) = "00000" then tone <= r(7 downto 0); end if;
                if hcnt > 508 and r(20 downto 9) = x"000" then snd <= r(4 downto 0); end if;
            end if;
            -- character and colour RAM: latency 1 clock
            chr <= x"2e"; col <= x"F"; -- blank character
            if frame >= 2 then
                chr <= std_logic_vector(unsigned(ar(7 downto 0)) + to_unsigned(frame * 7 mod 256, 8));
                col <= ar(4 downto 1) xor ar(8 downto 5);
            end if;
        end if;
    end process;

    vr : entity ref.CRAZYBALLOON_VIDEO port map (
        I_HCNT => std_logic_vector(hcnt), I_VCNT => std_logic_vector(vcnt), I_CHAR => chr,
        I_COL => col, I_CLEAR => clr, I_FLIP => flip, O_COLLIDE => cr, O_VADDR => ar,
        I_SPRITE_H => sh, I_SPRITE_V => sv, I_SPRITE_C => sc, I_SPRITE_I => si,
        dn_addr => dn_addr, dn_data => dn_data, dn_wr => dn_wr, dn_ld => dn_ld,
        O_RED => pr(1 downto 0), O_GREEN => pr(3 downto 2), O_BLUE => pr(5 downto 4),
        PIX_CLK => clk_div(0), CLK => clk);
    vd : entity work.CRAZYBALLOON_VIDEO port map (
        I_HCNT => std_logic_vector(hcnt), I_VCNT => std_logic_vector(vcnt), I_CHAR => chr,
        I_COL => col, I_CLEAR => clr, I_FLIP => flip, O_COLLIDE => cd, O_VADDR => ad,
        I_SPRITE_H => sh, I_SPRITE_V => sv, I_SPRITE_C => sc, I_SPRITE_I => si,
        dn_addr => x"0000", dn_data => x"00", dn_wr => '0', dn_ld => '0',
        O_RED => pd(1 downto 0), O_GREEN => pd(3 downto 2), O_BLUE => pd(5 downto 4),
        PIX_CLK => clk_div(0), CLK => clk);

    ur : entity ref.CRAZYBALLOON_AUDIO port map (
        I_HCNT => hcnt(5), I_MUSIC_ON => snd(0), I_TONE => tone, I_LAUGH => snd(1),
        I_EXPLODE => snd(2), I_BREATH => snd(3), I_APPEAR => snd(4), I_RESET => run,
        O_AUDIO => sr, CLK => clk);
    ud : entity work.CRAZYBALLOON_AUDIO port map (
        I_HCNT => ce5, I_MUSIC_ON => snd(0), I_TONE => tone, I_LAUGH => snd(1),
        I_EXPLODE => snd(2), I_BREATH => snd(3), I_APPEAR => snd(4), I_RESET => run,
        O_AUDIO => sd, CLK => clk);

    load : process
        file h : text open read_mode is "image.mem";
        variable l : line;
        variable b : std_logic_vector(7 downto 0);
        variable a : natural := 0;
    begin
        while not endfile(h) loop
            readline(h, l);
            hread(l, b);
            if a >= 16#4000# then
                wait until falling_edge(clk);
                dn_addr <= std_logic_vector(to_unsigned(a, 16));
                dn_data <= b;
                dn_wr <= '1';
            end if;
            a := a + 1;
        end loop;
        wait until falling_edge(clk);
        dn_wr <= '0';
        wait until falling_edge(clk);
        dn_ld <= '0';
        run <= '1';
        wait;
    end process;

    check : process
        variable n, ddiff, sdiff, hits, changes : natural := 0;
        variable cd_d : std_logic_vector(11 downto 0) := (others => '0');
        variable sd_d : std_logic_vector(15 downto 0) := (others => '0');
        file fr : text open write_mode is "balloon_ref.pbm";
        file fd : text open write_mode is "balloon_dut.pbm";
        variable l : line;
    begin
        write(l, string'("P1 256 224")); writeline(fr, l);
        write(l, string'("P1 256 224")); writeline(fd, l);
        loop
            wait until falling_edge(clk);
            if frame >= 1 then
                n := n + 1;
                if pr /= pd or cr /= cd or ar /= ad then
                    if ddiff = 0 then report "first video difference, clock " & integer'image(n); end if;
                    ddiff := ddiff + 1;
                end if;
                if sd /= sr and sd /= sr_d then
                    if sdiff = 0 then report "first audio difference, clock " & integer'image(n); end if;
                    sdiff := sdiff + 1;
                end if;
                if cd /= cd_d and cd /= x"000" then hits := hits + 1; end if;
                if sd /= sd_d then changes := changes + 1; end if;
                cd_d := cd; sd_d := sd;
            end if;
            sr_d <= sr;
            if frame = 1 and clk_div(0) = '1' and hcnt(8) = '1' and vcnt >= 288 then
                if pr = "000000" then write(l, 0); else write(l, 1); end if; writeline(fr, l);
                if pd = "000000" then write(l, 0); else write(l, 1); end if; writeline(fd, l);
            end if;
            if frame = FRAMES then
                write(l, "RESULT clocks " & integer'image(n) & " video diff " &
                    integer'image(ddiff) & " audio diff " & integer'image(sdiff) &
                    " collision values " & integer'image(hits) & " audio changes " &
                    integer'image(changes));
                writeline(output, l);
                done <= true;
                wait;
            end if;
        end loop;
    end process;
end architecture;
