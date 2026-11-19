---------------------------------------------------------------------------------
-- Basys 3 shell for the MiSTer-devel ports: the board-side logic of the port tops.
-- See forks/shell/SPEC.md in retro_comp_basys3.
---------------------------------------------------------------------------------
-- License: MIT (see LICENSE)
---------------------------------------------------------------------------------
--
-- Board side:
--  VGA, 31 kHz (scandoubler, sw14 up: scanlines). sw13 up: 15 kHz RGB, composite
--   sync on HS
--  USB keyboard on the USB-HID host connector (MAME default keys, kbd_joystick)
--  Atari-type joystick on Pmod JXADC, pins 1/2/3/4/7 = right/left/down/up/fire
--  PmodAMP2 with speaker on Pmod JA, pins 1/2/4, sw15 up: audio off
--  Buttons: btnU, btnD coin, btnL start 1, btnR start 2, btnC reset
-- Core side:
--  clk_sys: core clock (input registers, keyboard, synchronizers, DAC)
--  clk_vid: scandoubler and VGA output clock, 4 x pixel rate (the scandoubler samples
--   at clk_vid / 4). clk_sys itself, or a faster clock of the same MMCM
--  r, g, b: 6 bits each (expand6 in basys3_shell_pkg)
--  joy: BBBBFRLDU, active high, keyboard ORed with stick and buttons
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity basys3_shell is
generic (
    AUDIO_BITS : natural := 16;
    AUDIO_SIGNED : boolean := false;
    SYNC_HIGH : boolean := false;
    LED_EXT : boolean := false
);
port (
    -- Board.
    btnC : in std_logic;
    btnU : in std_logic;
    btnD : in std_logic;
    btnL : in std_logic;
    btnR : in std_logic;
    sw : in std_logic_vector(15 downto 13);
    vga_r : out std_logic_vector(3 downto 0);
    vga_g : out std_logic_vector(3 downto 0);
    vga_b : out std_logic_vector(3 downto 0);
    hsync : out std_logic;
    vsync : out std_logic;
    ps2_clk : in std_logic;
    ps2_dat : in std_logic;
    JA : out std_logic_vector(3 downto 0);
    JXADC : in std_logic_vector(4 downto 0);
    led : out std_logic_vector(15 downto 0);
    -- Core.
    clk_sys : in std_logic;
    clk_vid : in std_logic;
    locked : in std_logic;
    reset : out std_logic;
    r : in std_logic_vector(5 downto 0);
    g : in std_logic_vector(5 downto 0);
    b : in std_logic_vector(5 downto 0);
    hs : in std_logic;
    vs : in std_logic;
    hblank : in std_logic;
    vblank : in std_logic;
    audio : in std_logic_vector(AUDIO_BITS - 1 downto 0);
    joy : out std_logic_vector(8 downto 0);
    fn_pulse : out std_logic_vector(7 downto 0);
    fn_toggle : out std_logic_vector(7 downto 0);
    led_in : in std_logic_vector(15 downto 0) := (others => '0')
);
end basys3_shell;

architecture struct of basys3_shell is

    signal sd_r : std_logic_vector(5 downto 0);
    signal sd_g : std_logic_vector(5 downto 0);
    signal sd_b : std_logic_vector(5 downto 0);
    signal sd_hs_n : std_logic;
    signal sd_vs_n : std_logic;
    signal r_x2 : std_logic_vector(5 downto 0);
    signal g_x2 : std_logic_vector(5 downto 0);
    signal b_x2 : std_logic_vector(5 downto 0);
    signal hs_x2 : std_logic;
    signal vs_x2 : std_logic;
    signal scanlines : std_logic_vector(1 downto 0);
    --
    signal dac_in : std_logic_vector(AUDIO_BITS - 1 downto 0);
    signal audio_pwm : std_logic;
    --
    signal kbd_intr : std_logic;
    signal kbd_scancode : std_logic_vector(7 downto 0);
    signal kbd_joy : std_logic_vector(9 downto 0);
    signal kbd_fn_pulse : std_logic_vector(7 downto 0);
    signal kbd_fn_toggle : std_logic_vector(7 downto 0);
    signal ps2_clk_meta : std_logic;
    signal ps2_clk_s : std_logic;
    signal ps2_dat_meta : std_logic;
    signal ps2_dat_s : std_logic;
    signal btn_meta : std_logic_vector(3 downto 0);
    signal btn_s : std_logic_vector(3 downto 0);
    signal stick_meta : std_logic_vector(4 downto 0);
    signal stick_s : std_logic_vector(4 downto 0);
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of btn_meta, btn_s, stick_meta, stick_s : signal is "TRUE";
    attribute ASYNC_REG of ps2_clk_meta, ps2_clk_s : signal is "TRUE";
    attribute ASYNC_REG of ps2_dat_meta, ps2_dat_s : signal is "TRUE";

begin

    -- Reset: btnC, held until the MMCM locks.
    reset <= btnC or not locked;

    ---------------------------------------------------------------------------
    -- Video. Scandoubler input: active low syncs, black during blanking.
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            if hblank = '1' or vblank = '1' then
                sd_r <= (others => '0');
                sd_g <= (others => '0');
                sd_b <= (others => '0');
            else
                sd_r <= r;
                sd_g <= g;
                sd_b <= b;
            end if;
            if SYNC_HIGH then
                sd_hs_n <= not hs;
                sd_vs_n <= not vs;
            else
                sd_hs_n <= hs;
                sd_vs_n <= vs;
            end if;
        end if;
    end process;

    -- Scanlines with sw14 up: alternate lines at 50 % brightness (31 kHz output only).
    scanlines <= "10" when sw(14) = '1' else "00";

    dblscan : entity work.scandoubler
    port map (
        clk_sys => clk_vid,
        scanlines => scanlines,
        r_in => sd_r,
        g_in => sd_g,
        b_in => sd_b,
        hs_in => sd_hs_n,
        vs_in => sd_vs_n,
        r_out => r_x2,
        g_out => g_x2,
        b_out => b_x2,
        hs_out => hs_x2,
        vs_out => vs_x2
    );

    -- sw13 down: 31 kHz VGA (scandoubler). Up: 15 kHz with composite sync on HS.
    process(clk_vid)
    begin
        if rising_edge(clk_vid) then
            if sw(13) = '0' then
                vga_r <= r_x2(5 downto 2);
                vga_g <= g_x2(5 downto 2);
                vga_b <= b_x2(5 downto 2);
                hsync <= hs_x2;
                vsync <= vs_x2;
            else
                vga_r <= sd_r(5 downto 2);
                vga_g <= sd_g(5 downto 2);
                vga_b <= sd_b(5 downto 2);
                hsync <= sd_hs_n and sd_vs_n; -- composite sync, active low
                vsync <= '1';
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- Keyboard.
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            ps2_clk_meta <= ps2_clk;
            ps2_clk_s <= ps2_clk_meta;
            ps2_dat_meta <= ps2_dat;
            ps2_dat_s <= ps2_dat_meta;
        end if;
    end process;

    keyboard : entity work.io_ps2_keyboard
    port map (
        clk => clk_sys,
        kbd_clk => ps2_clk_s,
        kbd_dat => ps2_dat_s,
        interrupt => kbd_intr,
        scancode => kbd_scancode
    );

    joystick : entity work.kbd_joystick
    port map (
        clk => clk_sys,
        kbdint => kbd_intr,
        kbdscancode => kbd_scancode,
        joy_BBBBFRLDU => kbd_joy,
        fn_pulse => kbd_fn_pulse,
        fn_toggle => kbd_fn_toggle
    );
    fn_pulse <= kbd_fn_pulse;
    fn_toggle <= kbd_fn_toggle;

    ---------------------------------------------------------------------------
    -- Buttons and JXADC joystick (active low, pins 1/2/3/4/7 = R/L/D/U/fire):
    -- 2-FF synchronizers, ORed with the keyboard.
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            btn_meta <= btnU & btnD & btnL & btnR;
            btn_s <= btn_meta;
            stick_meta <= JXADC;
            stick_s <= stick_meta;
        end if;
    end process;

    joy(0) <= kbd_joy(0) or not stick_s(3); -- up
    joy(1) <= kbd_joy(1) or not stick_s(2); -- down
    joy(2) <= kbd_joy(2) or not stick_s(1); -- left
    joy(3) <= kbd_joy(3) or not stick_s(0); -- right
    joy(4) <= kbd_joy(4) or not stick_s(4); -- fire 1
    joy(5) <= kbd_joy(5) or btn_s(1); -- start 1: btnL
    joy(6) <= kbd_joy(6) or btn_s(0); -- start 2: btnR
    joy(7) <= kbd_joy(7) or btn_s(3) or btn_s(2); -- coin: btnU, btnD
    joy(8) <= kbd_joy(8); -- fire 2: X

    ---------------------------------------------------------------------------
    -- Audio: 1-bit delta-sigma DAC to the PmodAMP2. Signed input to offset binary.
    dac_in <= (not audio(AUDIO_BITS - 1)) & audio(AUDIO_BITS - 2 downto 0)
        when AUDIO_SIGNED else audio;

    u_dac : entity work.dac
    generic map (
        msbi_g => AUDIO_BITS - 1
    )
    port map (
        clk_i => clk_sys,
        res_n_i => '1',
        dac_i => dac_in,
        dac_o => audio_pwm
    );

    JA(0) <= audio_pwm;
    JA(1) <= '1'; -- PmodAMP2 GAIN (JA2), active low: fixed low gain
    JA(2) <= '0';
    JA(3) <= not sw(15); -- PmodAMP2 SHUTD (JA4), active low: sw15 up = audio off

    led <= led_in when LED_EXT else (others => '0');

end struct;
