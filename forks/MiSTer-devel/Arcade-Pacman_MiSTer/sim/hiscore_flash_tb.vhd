-- Test bench of hiscore_flash (dev only, not part of the fork). Run: run_sim.sh.
-- hiscore_flash with the Pac-Man hiscore.v, a game RAM model and the SPI
-- flash model. Three power-ups (sets 0-2) share the flash, one powered at a time.
--
--   Set 0: erased flash, nothing restored. Saves: defaults (sector 0, seq 1), S1
--          (sector 1, seq 2), S2 (sector 0, seq 3). S3: power cut after the erase of
--          sector 1, before its program.
--   Set 1: S2 restored (sector 0, seq 3). No save while unchanged. S4 saved
--          (sector 1, seq 4).
--   Set 2: S4 restored.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity hiscore_flash_tb is
end hiscore_flash_tb;

architecture sim of hiscore_flash_tb is

    constant T_CLK    : time := 41.11 ns;   -- 24.324 MHz
    constant CLK_HZ   : natural := 4000;    -- check every 4000 clocks (about 164 us)
    constant SAVE_LEN : natural := 11;
    constant CFG_LEN  : natural := 40;

    type bytes_t is array(natural range <>) of std_logic_vector(7 downto 0);

    -- Pac-Man MRA, rom index 3.
    constant CFG : bytes_t(0 to CFG_LEN - 1) := (
        x"00", x"00", x"00", x"00", x"00", x"FF", x"00", x"02",
        x"00", x"02", x"00", x"01", x"00", x"FF", x"02", x"00",
        x"00", x"00", x"4E", x"88", x"00", x"04", x"00", x"00",
        x"00", x"00", x"43", x"ED", x"00", x"06", x"40", x"40",
        x"00", x"00", x"43", x"D1", x"00", x"01", x"48", x"48");

    -- Game RAM address (12 bits) of each save byte.
    type addr_tab_t is array(0 to SAVE_LEN - 1) of natural;
    constant SAVE_ADDR : addr_tab_t := (
        16#E88#, 16#E89#, 16#E8A#, 16#E8B#,
        16#3ED#, 16#3EE#, 16#3EF#, 16#3F0#, 16#3F1#, 16#3F2#, 16#3D1#);

    constant DEFAULTS : bytes_t(0 to SAVE_LEN - 1) := (
        x"00", x"00", x"00", x"00", x"40", x"40", x"40", x"40", x"40", x"40", x"48");
    constant S1 : bytes_t(0 to SAVE_LEN - 1) := (
        x"00", x"10", x"00", x"00", x"40", x"40", x"30", x"31", x"30", x"30", x"48");
    constant S2 : bytes_t(0 to SAVE_LEN - 1) := (
        x"50", x"23", x"01", x"00", x"40", x"31", x"32", x"33", x"35", x"30", x"48");
    constant S3 : bytes_t(0 to SAVE_LEN - 1) := (
        x"90", x"99", x"02", x"00", x"40", x"32", x"30", x"39", x"39", x"39", x"48");
    constant S4 : bytes_t(0 to SAVE_LEN - 1) := (
        x"10", x"45", x"03", x"00", x"40", x"33", x"34", x"35", x"31", x"30", x"48");

    component hiscore
    generic(
        HS_ADDRESSWIDTH  : integer := 10;
        HS_SCOREWIDTH    : integer := 8;
        HS_CONFIGINDEX   : integer := 3;
        HS_DUMPINDEX     : integer := 4;
        CFG_ADDRESSWIDTH : integer := 4;
        CFG_LENGTHWIDTH  : integer := 1
    );
    port(
        clk              : in  std_logic;
        paused           : in  std_logic;
        reset            : in  std_logic;
        autosave         : in  std_logic;
        ioctl_upload     : in  std_logic;
        ioctl_upload_req : out std_logic;
        ioctl_download   : in  std_logic;
        ioctl_wr         : in  std_logic;
        ioctl_addr       : in  std_logic_vector(24 downto 0);
        ioctl_index      : in  std_logic_vector(7 downto 0);
        OSD_STATUS       : in  std_logic;
        data_from_hps    : in  std_logic_vector(7 downto 0);
        data_from_ram    : in  std_logic_vector(7 downto 0);
        ram_address      : out std_logic_vector(HS_ADDRESSWIDTH - 1 downto 0);
        data_to_hps      : out std_logic_vector(7 downto 0);
        data_to_ram      : out std_logic_vector(7 downto 0);
        ram_write        : out std_logic;
        ram_intent_read  : out std_logic;
        ram_intent_write : out std_logic;
        pause_cpu        : out std_logic;
        configured       : out std_logic
    );
    end component;

    constant N : natural := 3;
    type sl_arr is array(0 to N - 1) of std_logic;
    type v4_arr is array(0 to N - 1) of std_logic_vector(3 downto 0);
    type v8_arr is array(0 to N - 1) of std_logic_vector(7 downto 0);
    type v12_arr is array(0 to N - 1) of std_logic_vector(11 downto 0);

    signal clk      : std_logic := '0';
    signal pwr      : sl_arr := (others => '0');
    signal act      : natural range 0 to N - 1 := 0;
    signal rst      : sl_arr;
    signal rest     : sl_arr;
    signal saving   : sl_arr;
    signal pause    : sl_arr;
    signal qdb      : v4_arr;
    signal cs       : sl_arr;
    signal sck      : sl_arr;

    -- Game side write and read port of each RAM.
    signal g_we     : sl_arr := (others => '0');
    signal g_a      : v12_arr := (others => (others => '0'));
    signal g_d      : v8_arr := (others => (others => '0'));
    signal g_q      : v8_arr;

    -- Flash.
    signal f_sck    : std_logic;
    signal f_cs     : std_logic;
    signal f_di     : std_logic;
    signal f_do     : std_logic;
    signal f_busy   : std_logic;
    signal erases   : natural;
    signal programs : natural;

begin

    clk <= not clk after T_CLK / 2;

    -- Flash pins of the powered set.
    f_sck <= sck(act) when pwr(act) = '1' else '0';
    f_cs  <= cs(act) when pwr(act) = '1' else '1';
    f_di  <= qdb(act)(0);

    flash : entity work.spi_flash_model
    port map (
        sck      => f_sck,
        cs_n     => f_cs,
        di       => f_di,
        do       => f_do,
        busy     => f_busy,
        erases   => erases,
        programs => programs
    );

    gen_set : for i in 0 to N - 1 generate
        signal c        : std_logic;
        signal dl       : std_logic;
        signal up       : std_logic;
        signal wr       : std_logic;
        signal addr     : std_logic_vector(24 downto 0);
        signal idx      : std_logic_vector(7 downto 0);
        signal dout     : std_logic_vector(7 downto 0);
        signal din      : std_logic_vector(7 downto 0);
        signal req      : std_logic;
        signal osd      : std_logic;
        signal cfg_a    : std_logic_vector(8 downto 0);
        signal cfg_d    : std_logic_vector(7 downto 0);
        signal hs_a     : std_logic_vector(11 downto 0);
        signal hs_q     : std_logic_vector(7 downto 0) := (others => '0');
        signal hs_d     : std_logic_vector(7 downto 0);
        signal hs_we    : std_logic;
        type ram_t is array(0 to 4095) of std_logic_vector(7 downto 0);
        signal ram      : ram_t := (others => x"00");
    begin
        c <= clk and pwr(i);
        qdb(i)(1) <= f_do when act = i else 'Z';

        cfg_d <= CFG(to_integer(unsigned(cfg_a)))
                 when to_integer(unsigned(cfg_a)) < CFG_LEN
                 else x"00";

        bridge : entity work.hiscore_flash
        generic map (
            CLK_HZ        => CLK_HZ,
            CHECK_SECONDS => 1,
            PWR_CYCLES    => 64,
            SLOT_BASE     => x"3E0000",
            GAME_ID       => x"50414301",
            CFG_LEN       => CFG_LEN,
            SAVE_LEN      => SAVE_LEN,
            SIM           => true
        )
        port map (
            clk              => c,
            core_reset       => rst(i),
            cfg_addr         => cfg_a,
            cfg_data         => cfg_d,
            ioctl_download   => dl,
            ioctl_upload     => up,
            ioctl_wr         => wr,
            ioctl_addr       => addr,
            ioctl_index      => idx,
            ioctl_dout       => dout,
            ioctl_din        => din,
            ioctl_upload_req => req,
            osd_status       => osd,
            restored         => rest(i),
            saving           => saving(i),
            QspiDB           => qdb(i),
            QspiCSn          => cs(i),
            sck_o            => sck(i)
        );

        hi : hiscore
        generic map (
            HS_ADDRESSWIDTH  => 12,
            CFG_ADDRESSWIDTH => 3,
            CFG_LENGTHWIDTH  => 2
        )
        port map (
            clk              => c,
            paused           => pause(i),
            reset            => rst(i),
            autosave         => '1',
            ioctl_upload     => up,
            ioctl_upload_req => req,
            ioctl_download   => dl,
            ioctl_wr         => wr,
            ioctl_addr       => addr,
            ioctl_index      => idx,
            OSD_STATUS       => osd,
            data_from_hps    => dout,
            data_from_ram    => hs_q,
            ram_address      => hs_a,
            data_to_hps      => din,
            data_to_ram      => hs_d,
            ram_write        => hs_we,
            ram_intent_read  => open,
            ram_intent_write => open,
            pause_cpu        => pause(i),
            configured       => open
        );

        -- Game RAM: hiscore port (registered read) and game port.
        process(c)
        begin
            if rising_edge(c) then
                if hs_we = '1' then
                    ram(to_integer(unsigned(hs_a))) <= hs_d;
                end if;
                if g_we(i) = '1' then
                    ram(to_integer(unsigned(g_a(i)))) <= g_d(i);
                end if;
                hs_q <= ram(to_integer(unsigned(hs_a)));
            end if;
        end process;
        g_q(i) <= ram(to_integer(unsigned(g_a(i))));

        -- Event log.
        process(c)
            variable osd_r, req_r, up_r, dl_r : std_logic := '0';
        begin
            if rising_edge(c) then
                if osd = '1' and osd_r = '0' then
                    report "set " & integer'image(i) & ": check";
                end if;
                if req = '1' and req_r = '0' then
                    report "set " & integer'image(i) & ": save request";
                end if;
                if dl /= dl_r then
                    report "set " & integer'image(i) & ": download " & std_logic'image(dl)
                        & " index " & integer'image(to_integer(unsigned(idx)));
                end if;
                if hs_we = '1' then
                    report "set " & integer'image(i) & ": restore write "
                        & integer'image(to_integer(unsigned(hs_a))) & " = "
                        & integer'image(to_integer(unsigned(hs_d)));
                end if;
                if up /= up_r then
                    report "set " & integer'image(i) & ": upload " & std_logic'image(up);
                end if;
                osd_r := osd;
                req_r := req;
                up_r  := up;
                dl_r  := dl;
            end if;
        end process;
    end generate;

    process
        variable saves : natural := 0;

        -- Game write of the save bytes, while the CPU is not paused.
        procedure put(s : natural; v : bytes_t) is
        begin
            for j in 0 to SAVE_LEN - 1 loop
                if pause(s) = '1' then
                    wait until pause(s) = '0';
                end if;
                wait until rising_edge(clk);
                g_we(s) <= '1';
                g_a(s)  <= std_logic_vector(to_unsigned(SAVE_ADDR(j), 12));
                g_d(s)  <= v(j);
                wait until rising_edge(clk);
                g_we(s) <= '0';
            end loop;
        end procedure;

        -- Compare the save bytes in the game RAM of set s with v.
        procedure expect(s : natural; v : bytes_t; what : string) is
            variable good : boolean;
        begin
            for tries in 0 to 400 loop
                good := true;
                for j in 0 to SAVE_LEN - 1 loop
                    g_a(s) <= std_logic_vector(to_unsigned(SAVE_ADDR(j), 12));
                    wait for 1 ns;
                    if g_q(s) /= v(j) then
                        good := false;
                    end if;
                end loop;
                exit when good;
                wait for 10 us;
            end loop;
            if not good then
                for j in 0 to SAVE_LEN - 1 loop
                    g_a(s) <= std_logic_vector(to_unsigned(SAVE_ADDR(j), 12));
                    wait for 1 ns;
                    report "byte " & integer'image(j) & ": got "
                        & integer'image(to_integer(unsigned(g_q(s)))) & ", expected "
                        & integer'image(to_integer(unsigned(v(j))));
                end loop;
            end if;
            assert good report "FAIL: " & what severity failure;
            report "ok: " & what;
        end procedure;

        -- Wait for the end of the next flash write of set s.
        procedure saved(s : natural; what : string) is
        begin
            wait until saving(s) = '1' for 2 ms;
            assert saving(s) = '1' report "FAIL: no save, " & what severity failure;
            wait until saving(s) = '0' for 2 ms;
            assert saving(s) = '0' report "FAIL: save not done, " & what severity failure;
            saves := saves + 1;
            report "ok: saved " & what & ", programs " & integer'image(programs);
        end procedure;

    begin
        -- Set 0: erased flash.
        act <= 0;
        pwr(0) <= '1';
        wait until rst(0) = '0';
        assert rest(0) = '0' report "FAIL: set 0 restored from an erased flash"
            severity failure;
        put(0, DEFAULTS);
        saved(0, "defaults");
        put(0, S1);
        saved(0, "S1");
        put(0, S2);
        saved(0, "S2");
        put(0, S3);
        wait until erases = 4 for 2 ms;
        assert erases = 4 report "FAIL: no erase for S3" severity failure;
        -- Erase counted at its CS rise, busy from then on: cut at the busy end.
        wait for 1 ns;
        if f_busy = '1' then
            wait until f_busy = '0';
        end if;
        pwr(0) <= '0';
        report "ok: power cut after the erase, programs " & integer'image(programs);
        assert programs = 3 report "FAIL: program after the cut erase" severity failure;
        wait for 10 us;

        -- Set 1: S2 restored.
        act <= 1;
        pwr(1) <= '1';
        wait until rst(1) = '0';
        assert rest(1) = '1' report "FAIL: set 1 found no valid save" severity failure;
        put(1, DEFAULTS);
        expect(1, S2, "set 1 restored S2");
        wait for 400 us;
        assert programs = 3 report "FAIL: save without a change" severity failure;
        report "ok: no save without a change";
        put(1, S4);
        saved(1, "S4");
        pwr(1) <= '0';
        wait for 10 us;

        -- Set 2: S4 restored.
        act <= 2;
        pwr(2) <= '1';
        wait until rst(2) = '0';
        assert rest(2) = '1' report "FAIL: set 2 found no valid save" severity failure;
        put(2, DEFAULTS);
        expect(2, S4, "set 2 restored S4");

        report "PASS" severity note;
        std.env.finish;
    end process;

    -- Watchdog.
    process
    begin
        wait for 20 ms;
        report "FAIL: timeout" severity failure;
    end process;

end sim;
