-- Equivalence bench of the VLM5030 copy (PORTING_SPEC.md section 3b): the upstream model
-- vlm5030_gl against vlm5030_gl_ce, same stimulus, each with its own registered ROM read.
--
-- The outputs are compared at each oscillator enable, before the clock edge: the
-- synchronous set and reset of the copy act up to one clock later than upstream, and must
-- have settled within one oscillator period.
--
-- Generics:
--   DIV     clocks per oscillator enable (0: 824/120, the ratio of the Jailbreak port)
--   PHRASE  first phrase number, RUN_MS time per phrase in oscillator milliseconds
--   PHRASES number of phrases, RESTART: start each phrase during the previous one
--   ROM     speech ROM, one hex byte per line

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity vlm5030_equiv_tb is
generic (
    DIV     : natural := 0;
    PHRASE  : natural := 1;
    PHRASES : natural := 1;
    RUN_MS  : natural := 20;
    RESTART : natural := 0;
    ROM     : string := "jb_ep9.mem"
);
end vlm5030_equiv_tb;

architecture sim of vlm5030_equiv_tb is

    type rom_t is array(0 to 8191) of std_logic_vector(7 downto 0);

    impure function load(name : string) return rom_t is
        file f : text open read_mode is name;
        variable l : line;
        variable c : character;
        variable v : integer;
        variable m : rom_t;
    begin
        for i in rom_t'range loop
            readline(f, l);
            v := 0;
            for k in 0 to 1 loop
                read(l, c);
                case c is
                    when '0' to '9' => v := v * 16 + character'pos(c) - character'pos('0');
                    when 'a' to 'f' => v := v * 16 + character'pos(c) - character'pos('a') + 10;
                    when others => report "ROM format" severity failure;
                end case;
            end loop;
            m(i) := std_logic_vector(to_unsigned(v, 8));
        end loop;
        return m;
    end function;

    constant MEM : rom_t := load(ROM);
    constant OSC_PER_MS : natural := 3580;

    signal clk     : std_logic := '0';
    signal oscen   : std_logic := '0';
    signal rst     : std_logic := '0';
    signal start   : std_logic := '0';
    signal latch   : std_logic_vector(7 downto 0) := x"00";
    signal lat_en  : std_logic := '1';
    signal running : boolean := true;

    type a_t is array(0 to 1) of std_logic_vector(15 downto 0);
    type d_t is array(0 to 1) of std_logic_vector(7 downto 0);
    type o_t is array(0 to 1) of std_logic_vector(9 downto 0);
    type p_t is array(0 to 1) of std_logic_vector(5 downto 0);
    signal a, a_q  : a_t;
    signal d, q    : d_t := (others => x"00");
    signal me_l, bsy, mte, tst2, tst4 : std_logic_vector(0 to 1);
    signal dao     : p_t;
    signal audio   : o_t;

    signal n_osc, n_diff, n_change, n_read, n_undef : natural := 0;
    signal phr, busy_starts : natural := 0;

begin

    clk <= not clk after 20 ns when running else '0';

    -- Oscillator enable and inputs change after the clock edge: the clock of the upstream
    -- model is one delta cycle late.
    process(clk)
        variable cnt : natural := 0;
        variable en  : std_logic;
    begin
        if rising_edge(clk) then
            en := '0';
            if DIV = 0 then
                cnt := cnt + 120;
                if cnt >= 824 then
                    cnt := cnt - 824;
                    en := '1';
                end if;
            else
                cnt := cnt + 1;
                if cnt >= DIV then
                    cnt := 0;
                    en := '1';
                end if;
            end if;
            oscen <= en after 1 ns;
        end if;
    end process;

    roms : for i in 0 to 1 generate
        process(clk)
        begin
            if rising_edge(clk) then
                if not is_x(a(i)(12 downto 0)) then
                    q(i) <= MEM(to_integer(unsigned(a(i)(12 downto 0)))) after 1 ns;
                end if;
            end if;
        end process;
        d(i) <= latch when lat_en = '1' else q(i) when me_l(i) = '0' else x"FF";
    end generate;

    ref : entity work.vlm5030_gl
    port map (
        i_clk => clk, i_oscen => oscen, i_rst => rst, i_start => start, i_vcu => '0',
        i_vref => '1', i_tst1 => '0', o_tst2 => tst2(0), i_tst3 => '1', o_tst4 => tst4(0),
        i_d => d(0), o_a => a(0), o_me_l => me_l(0), o_mte => mte(0), o_bsy => bsy(0),
        o_dao => dao(0), o_audio => audio(0)
    );

    dut : entity work.vlm5030_gl_ce
    port map (
        i_clk => clk, i_oscen => oscen, i_rst => rst, i_start => start, i_vcu => '0',
        i_vref => '1', i_tst1 => '0', o_tst2 => tst2(1), i_tst3 => '1', o_tst4 => tst4(1),
        i_d => d(1), o_a => a(1), o_me_l => me_l(1), o_mte => mte(1), o_bsy => bsy(1),
        o_dao => dao(1), o_audio => audio(1)
    );

    -- Compare. Undefined values of the reference count apart and must match as well.
    process(clk)
        variable last : std_logic_vector(9 downto 0) := (others => '0');
        variable me_r, bsy_r : std_logic := '1';
    begin
        if rising_edge(clk) and oscen = '1' then
            n_osc <= n_osc + 1;
            if a(0) /= a(1) or me_l(0) /= me_l(1) or bsy(0) /= bsy(1) or mte(0) /= mte(1)
                or tst4(0) /= tst4(1) or dao(0) /= dao(1) or audio(0) /= audio(1) then
                n_diff <= n_diff + 1;
                if n_diff < 10 then
                    report "difference at oscillator clock " & integer'image(n_osc)
                        severity warning;
                end if;
            end if;
            if is_x(a(0)) or is_x(audio(0)) or is_x(bsy(0)) then
                n_undef <= n_undef + 1;
            end if;
            if audio(0) /= last then n_change <= n_change + 1; end if;
            last := audio(0);
            if me_l(0) = '0' and me_r = '1' then n_read <= n_read + 1; end if;
            me_r := me_l(0);
            if bsy(0) = '1' and bsy_r = '0' then busy_starts <= busy_starts + 1; end if;
            bsy_r := bsy(0);
        end if;
    end process;

    -- Host sequence of the game: reset with a mode byte, phrase number, start pulse.
    process
        procedure osc(n : natural) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk) and oscen = '1';
            end loop;
            wait for 2 ns;
        end procedure;
        variable l : line;
    begin
        osc(400);
        latch <= x"00";
        rst <= '1';
        osc(200);
        rst <= '0';
        osc(200);
        for i in 0 to PHRASES - 1 loop
            phr <= PHRASE + i;
            lat_en <= '1';
            latch <= std_logic_vector(to_unsigned(2 * (PHRASE + i), 8));
            osc(50);
            start <= '1';
            osc(400);
            start <= '0';
            osc(400);
            lat_en <= '0';
            osc(RUN_MS * OSC_PER_MS);
            if RESTART = 0 then
                while bsy(0) = '1' and n_osc < 100000000 loop
                    osc(OSC_PER_MS);
                end loop;
            end if;
            write(l, string'("phrase ") & integer'image(PHRASE + i) &
                ": oscillator clocks " & integer'image(n_osc) &
                ", differences " & integer'image(n_diff) &
                ", undefined " & integer'image(n_undef) &
                ", ROM reads " & integer'image(n_read) &
                ", audio changes " & integer'image(n_change) &
                ", busy starts " & integer'image(busy_starts));
            writeline(output, l);
        end loop;
        -- Reset during speech or idle.
        rst <= '1';
        osc(300);
        rst <= '0';
        osc(2000);
        write(l, string'("end: oscillator clocks ") & integer'image(n_osc) &
            ", differences " & integer'image(n_diff));
        writeline(output, l);
        running <= false;
        wait;
    end process;

end sim;
