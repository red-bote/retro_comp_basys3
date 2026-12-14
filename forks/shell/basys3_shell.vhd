---------------------------------------------------------------------------------
-- Basys 3 shell for the MiSTer-devel ports: the board-side logic of the port tops.
-- See forks/shell/SPEC.md in retro_comp_basys3.
---------------------------------------------------------------------------------
-- License: MIT (see LICENSE)
---------------------------------------------------------------------------------
--
-- Board side:
--  VGA, 31 kHz (scandoubler, sw14 down: scanlines). sw13 up: 15 kHz RGB, composite
--   sync on HS
--  USB keyboard on the USB-HID host connector (MAME default keys, kbd_joystick), or
--   with PS2_MOUSE a USB mouse there (PS/2 mouse host, packets on mouse; mouse_sw
--   selects mouse ('1') or keyboard ('0'); the port top drives PS2Clk/PS2Data low
--   from ps2_clk_oe/ps2_dat_oe, open drain)
--  Atari-type joystick on Pmod JXADC, pins 1/2/3/4/7 = right/left/down/up/fire
--  PmodAMP2 with speaker on Pmod JA, pins 1/2/4, sw15 up: audio off
--  Buttons: btnU, btnD coin, btnL start 1, btnR start 2, btnC reset
--  F8: audio level meter on the LEDs, off, peak, average (SPEC.md section 18)
--  F6/F7: volume down/up, 3 dB steps, -24 to +12 dB, power-on AUDIO_GAIN (SPEC.md
--   section 19.1)
-- Core side:
--  clk_sys: core clock (input registers, keyboard, synchronizers, DAC)
--  clk_vid: scandoubler and VGA output clock, 4 x pixel rate (the scandoubler samples
--   at clk_vid / 4). clk_sys itself, or a faster clock of the same MMCM
--  r, g, b: 6 bits each (expand6 in basys3_shell_pkg)
--  joy: BBBBFRLDU, active high, keyboard ORed with stick and buttons
--  mouse (PS2_MOUSE): MiSTer ps2_mouse format, bit 24 toggles per packet, 23-16 Y,
--   15-8 X, 7-0 status byte (buttons, signs). SYS_MHZ: clk_sys rate for its timing
--   and the keyboard timeout
--  Outline: white on the first and last displayed line and pixel (SPEC.md sections
--   15 and 19.2, test of the monitor window). Keyboard: F5 on/off (keyboard mode)
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- PS/2 mouse host (shell option PS2_MOUSE, forks/shell/SPEC.md section 11): after
-- reset and 100 ms, reset (FF, wait for AA 00), enable streaming (F4, wait for FA),
-- then 3-byte packets. A missing reply restarts the sequence (mouse plugged in later).
-- AA 00 while streaming (new device) enables again.
entity basys3_ps2_mouse is
generic (
    SYS_MHZ : natural := 24
);
port (
    clk : in std_logic;
    reset : in std_logic;
    ps2_clk : in std_logic; -- synchronized
    ps2_dat : in std_logic; -- synchronized
    ps2_clk_oe : out std_logic; -- '1': pull PS2Clk low
    ps2_dat_oe : out std_logic; -- '1': pull PS2Data low
    mouse : out std_logic_vector(24 downto 0)
);
end basys3_ps2_mouse;

architecture rtl of basys3_ps2_mouse is

    constant T_INHIBIT : natural := 150 * SYS_MHZ; -- clock low before a request
    constant T_START : natural := 20 * SYS_MHZ; -- data low before clock release
    constant T_FRAME : natural := 2000 * SYS_MHZ; -- gap that ends a partial frame
    constant T_ACK : natural := 25000 * SYS_MHZ; -- reply to a command, packet gap
    constant T_POWERUP : natural := 100000 * SYS_MHZ; -- 100 ms
    constant T_REPLY : natural := 1000000 * SYS_MHZ; -- 1 s, reset self test

    type state_t is (POWERUP, TX_INHIBIT, TX_START, TX_BITS, WAIT_AA, WAIT_00, WAIT_FA,
        STREAM);
    signal state : state_t := POWERUP;
    signal after_tx : state_t := WAIT_AA;
    signal timer : natural range 0 to T_REPLY := 0;

    signal clk_hist : std_logic_vector(7 downto 0) := (others => '1');
    signal clk_f : std_logic := '1';
    signal fall : std_logic := '0';
    signal idle : natural range 0 to T_FRAME := 0;

    signal rx_sr : std_logic_vector(10 downto 0) := (others => '0');
    signal rx_cnt : natural range 0 to 10 := 0;
    signal rx_byte : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_valid : std_logic := '0';

    signal tx_byte : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_cnt : natural range 0 to 10 := 0;
    signal clk_oe : std_logic := '0';
    signal dat_oe : std_logic := '0';

    signal pkt_idx : natural range 0 to 2 := 0;
    signal pkt0 : std_logic_vector(7 downto 0) := (others => '0');
    signal pkt1 : std_logic_vector(7 downto 0) := (others => '0');
    signal prev_aa : std_logic := '0';
    signal toggle : std_logic := '0';
    signal mouse_r : std_logic_vector(24 downto 0) := (others => '0');

    function odd_parity(v : std_logic_vector) return std_logic is
        variable p : std_logic := '1';
    begin
        for i in v'range loop
            p := p xor v(i);
        end loop;
        return p;
    end function;

begin

    ps2_clk_oe <= clk_oe;
    ps2_dat_oe <= dat_oe;
    mouse <= mouse_r;

    -- Clock line: 8-sample filter, falling edge.
    process(clk)
    begin
        if rising_edge(clk) then
            clk_hist <= clk_hist(6 downto 0) & ps2_clk;
            fall <= '0';
            if clk_hist = x"00" and clk_f = '1' then
                clk_f <= '0';
                fall <= '1';
            elsif clk_hist = x"FF" then
                clk_f <= '1';
            end if;
        end if;
    end process;

    -- Receiver: 11-bit frames (start, 8 data LSB first, odd parity, stop), data read
    -- on the falling clock edge. Off while the host sends.
    process(clk)
        variable sr : std_logic_vector(10 downto 0);
    begin
        if rising_edge(clk) then
            rx_valid <= '0';
            if state = TX_INHIBIT or state = TX_START or state = TX_BITS then
                rx_cnt <= 0;
                idle <= 0;
            elsif fall = '1' then
                idle <= 0;
                sr := ps2_dat & rx_sr(10 downto 1);
                rx_sr <= sr;
                if rx_cnt = 10 then
                    rx_cnt <= 0;
                    if sr(0) = '0' and sr(10) = '1' and
                        odd_parity(sr(8 downto 1)) = sr(9) then
                        rx_byte <= sr(8 downto 1);
                        rx_valid <= '1';
                    end if;
                else
                    rx_cnt <= rx_cnt + 1;
                end if;
            elsif idle = T_FRAME then
                rx_cnt <= 0;
            else
                idle <= idle + 1;
            end if;
        end if;
    end process;

    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                state <= POWERUP;
                timer <= 0;
                clk_oe <= '0';
                dat_oe <= '0';
            else
                if timer /= T_REPLY then
                    timer <= timer + 1;
                end if;
                case state is
                    when POWERUP =>
                        clk_oe <= '0';
                        dat_oe <= '0';
                        if timer >= T_POWERUP then
                            tx_byte <= x"FF";
                            after_tx <= WAIT_AA;
                            state <= TX_INHIBIT;
                            timer <= 0;
                        end if;

                    -- Host to device: clock low, data low (start), clock released,
                    -- then a bit on each falling device clock edge: 8 data, parity,
                    -- stop (data released); the 11th edge carries the acknowledge.
                    when TX_INHIBIT =>
                        clk_oe <= '1';
                        if timer >= T_INHIBIT then
                            dat_oe <= '1';
                            state <= TX_START;
                            timer <= 0;
                        end if;
                    when TX_START =>
                        if timer >= T_START then
                            clk_oe <= '0';
                            tx_cnt <= 0;
                            state <= TX_BITS;
                            timer <= 0;
                        end if;
                    when TX_BITS =>
                        if fall = '1' then
                            timer <= 0;
                            if tx_cnt < 8 then
                                dat_oe <= not tx_byte(tx_cnt);
                            elsif tx_cnt = 8 then
                                dat_oe <= not odd_parity(tx_byte);
                            else
                                dat_oe <= '0';
                            end if;
                            if tx_cnt = 10 then
                                state <= after_tx;
                            else
                                tx_cnt <= tx_cnt + 1;
                            end if;
                        elsif timer >= T_ACK then
                            state <= POWERUP;
                            timer <= 0;
                        end if;

                    when WAIT_AA =>
                        if rx_valid = '1' and rx_byte = x"AA" then
                            state <= WAIT_00;
                            timer <= 0;
                        elsif timer >= T_REPLY - 1 then
                            state <= POWERUP;
                            timer <= 0;
                        end if;
                    when WAIT_00 =>
                        if rx_valid = '1' or timer >= T_ACK then
                            tx_byte <= x"F4";
                            after_tx <= WAIT_FA;
                            state <= TX_INHIBIT;
                            timer <= 0;
                        end if;
                    when WAIT_FA =>
                        if rx_valid = '1' and rx_byte = x"FA" then
                            pkt_idx <= 0;
                            prev_aa <= '0';
                            state <= STREAM;
                            timer <= 0;
                        elsif rx_valid = '1' or timer >= T_ACK then
                            state <= POWERUP;
                            timer <= 0;
                        end if;

                    -- Packets: status (bit 3 set), X, Y.
                    when STREAM =>
                        if rx_valid = '1' then
                            timer <= 0;
                            if rx_byte = x"AA" then
                                prev_aa <= '1';
                            else
                                prev_aa <= '0';
                            end if;
                            if prev_aa = '1' and rx_byte = x"00" then
                                tx_byte <= x"F4";
                                after_tx <= WAIT_FA;
                                state <= TX_INHIBIT;
                            elsif pkt_idx = 0 then
                                if rx_byte(3) = '1' then
                                    pkt0 <= rx_byte;
                                    pkt_idx <= 1;
                                end if;
                            elsif pkt_idx = 1 then
                                pkt1 <= rx_byte;
                                pkt_idx <= 2;
                            else
                                mouse_r <= (not toggle) & rx_byte & pkt1 & pkt0;
                                toggle <= not toggle;
                                pkt_idx <= 0;
                            end if;
                        elsif timer >= T_ACK then
                            pkt_idx <= 0;
                        end if;
                end case;
            end if;
        end if;
    end process;

end rtl;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity basys3_shell is
generic (
    AUDIO_BITS : natural := 16;
    AUDIO_SIGNED : boolean := false;
    AUDIO_GAIN : integer := 0; -- dB, multiple of 3, -24 to +12.
    SYNC_HIGH : boolean := false;
    LED_EXT : boolean := false;
    PS2_MOUSE : boolean := false;
    SYS_MHZ : natural := 24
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
    led_in : in std_logic_vector(15 downto 0) := (others => '0');
    -- PS2_MOUSE only: '1' mouse, '0' keyboard (default).
    mouse_sw : in std_logic := '0';
    -- PS2_MOUSE only (else '0'; ports without a mouse leave them open).
    ps2_clk_oe : out std_logic;
    ps2_dat_oe : out std_logic;
    mouse : out std_logic_vector(24 downto 0);
    -- Keyboard third button: (2) Space, (1) X, (0) Left Ctrl; '0' outside keyboard
    -- mode (SPEC.md section 11).
    kbd_btn : out std_logic_vector(2 downto 0) := (others => '0')
);
end basys3_shell;

architecture struct of basys3_shell is

    signal sd_r : std_logic_vector(5 downto 0);
    signal sd_g : std_logic_vector(5 downto 0);
    signal sd_b : std_logic_vector(5 downto 0);
    signal sd_hs_n : std_logic;
    signal sd_vs_n : std_logic;
    signal sd_blank : std_logic;
    signal sd_vblank : std_logic;
    signal fr_r : std_logic_vector(5 downto 0);
    signal fr_g : std_logic_vector(5 downto 0);
    signal fr_b : std_logic_vector(5 downto 0);
    signal r_x2 : std_logic_vector(5 downto 0);
    signal g_x2 : std_logic_vector(5 downto 0);
    signal b_x2 : std_logic_vector(5 downto 0);
    signal hs_x2 : std_logic;
    signal vs_x2 : std_logic;
    signal scanlines : std_logic_vector(1 downto 0);
    --
    signal dac_in : std_logic_vector(AUDIO_BITS - 1 downto 0);
    signal audio_pwm : std_logic;
    -- Gain stage (SPEC.md section 19.1).
    type gain_table_t is array (0 to 12) of natural range 0 to 255;
    constant GAIN_M : gain_table_t :=
        (4, 6, 8, 11, 16, 23, 32, 45, 64, 90, 128, 181, 255);
    signal gain_idx : natural range 0 to 12 := 8 + AUDIO_GAIN / 3;
    signal gain_key_r : std_logic_vector(1 downto 0) := "00";
    signal gain_show : natural range 0 to SYS_MHZ * 1000000 := 0;
    signal gain_prod : signed(25 downto 0) := (others => '0');
    signal gain_dc : unsigned(15 downto 0) := x"8000";
    signal gain_y : unsigned(15 downto 0) := x"8000";
    signal gain_led : std_logic_vector(15 downto 0);
    -- Audio level meter (SPEC.md section 18).
    signal mtr_x16 : unsigned(15 downto 0);
    signal mtr_mode : unsigned(1 downto 0) := "00";
    signal mtr_key_r : std_logic := '0';
    signal mtr_div : unsigned(8 downto 0) := (others => '0');
    signal mtr_dc : unsigned(29 downto 0) := "10" & x"0000000";
    signal mtr_peak : unsigned(14 downto 0) := (others => '0');
    signal mtr_acc : unsigned(30 downto 0) := (others => '0');
    signal mtr_cnt : unsigned(15 downto 0) := (others => '0');
    signal mtr_avg : unsigned(14 downto 0) := (others => '0');
    signal mtr_led : std_logic_vector(15 downto 0) := (others => '0');
    --
    -- Keyboard timeout (SPEC.md section 21): 100 us, at least the decoder default 5000
    -- (clk_sys up to 50 MHz unchanged). A PS/2 bit takes 60 to 100 us.
    function kbd_timeout_for(mhz : natural) return natural is
    begin
        if 100 * mhz > 5000 then
            return 100 * mhz;
        end if;
        return 5000;
    end function;
    constant KBD_TIMEOUT : natural := kbd_timeout_for(SYS_MHZ);
    signal kbd_intr : std_logic;
    signal kbd_scancode : std_logic_vector(7 downto 0);
    signal kbd_joy_raw : std_logic_vector(9 downto 0);
    signal kbd_fn_pulse_raw : std_logic_vector(7 downto 0);
    signal kbd_fn_toggle_raw : std_logic_vector(7 downto 0);
    signal kbd_joy : std_logic_vector(9 downto 0);
    signal kbd_fn_pulse : std_logic_vector(7 downto 0);
    signal kbd_fn_toggle : std_logic_vector(7 downto 0);
    signal kbd_clk_i : std_logic;
    signal kbd_dat_i : std_logic;
    signal m_clk_oe : std_logic := '0';
    signal m_dat_oe : std_logic := '0';
    signal m_mouse : std_logic_vector(24 downto 0) := (others => '0');
    signal m_rst : std_logic;
    signal ps2_clk_meta : std_logic;
    signal ps2_clk_s : std_logic;
    signal ps2_dat_meta : std_logic;
    signal ps2_dat_s : std_logic;
    signal rst : std_logic;
    signal rst_cnt : unsigned(14 downto 0) := (others => '0');
    signal core_rst : std_logic := '1';
    signal btn_meta : std_logic_vector(3 downto 0);
    signal btn_s : std_logic_vector(3 downto 0);
    signal stick_meta : std_logic_vector(4 downto 0);
    signal stick_s : std_logic_vector(4 downto 0);
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of btn_meta, btn_s, stick_meta, stick_s : signal is "TRUE";
    attribute ASYNC_REG of ps2_clk_meta, ps2_clk_s : signal is "TRUE";
    attribute ASYNC_REG of ps2_dat_meta, ps2_dat_s : signal is "TRUE";
    -- Outline on/off (SPEC.md sections 15 and 19.2): F5 toggle in clk_sys, synchronized
    -- to clk_vid.
    signal fr_on : std_logic := '0';
    signal fr_key_r : std_logic := '0';
    signal fr_on_meta : std_logic := '0';
    signal fr_on_s : std_logic := '0';
    attribute ASYNC_REG of fr_on_meta, fr_on_s : signal is "TRUE";

begin

    -- Reset: btnC, held until the MMCM locks.
    rst <= btnC or not locked;

    -- Core reset (SPEC.md section 20): asserted with rst, released 16384 clk_sys
    -- cycles later. Clears core state that clk_sys edges before the MMCM lock left
    -- (Xevious double POST).
    process(rst, clk_sys)
    begin
        if rst = '1' then
            rst_cnt <= (others => '0');
            core_rst <= '1';
        elsif rising_edge(clk_sys) then
            if rst_cnt(14) = '1' then
                core_rst <= '0';
            else
                rst_cnt <= rst_cnt + 1;
            end if;
        end if;
    end process;
    reset <= core_rst;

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
            sd_blank <= hblank or vblank;
            sd_vblank <= vblank;
            if SYNC_HIGH then
                sd_hs_n <= not hs;
                sd_vs_n <= not vs;
            else
                sd_hs_n <= hs;
                sd_vs_n <= vs;
            end if;
        end if;
    end process;

    -- Outline (SPEC.md section 15): white on the first and last displayed line and on
    -- the first and last displayed pixel. Pixels are the samples the scan doubler
    -- stores: a replica of its ce_x1 divider counts them. The last pixel and line
    -- come from the counts of the previous line and frame. Off at power-on, F5
    -- toggles (kept over reset).
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            fr_key_r <= kbd_fn_pulse(4);
            if kbd_fn_pulse(4) = '1' and fr_key_r = '0' then
                fr_on <= not fr_on;
            end if;
        end if;
    end process;

    process(clk_vid)
    begin
        if rising_edge(clk_vid) then
            fr_on_meta <= fr_on;
            fr_on_s <= fr_on_meta;
        end if;
    end process;

    frame_gen : block
        signal fr_hs_d : std_logic := '1';
        signal fr_div : unsigned(1 downto 0) := (others => '0');
        signal fr_lit : std_logic := '0'; -- Displayed samples in this line.
        signal fr_pix : natural range 0 to 2047 := 0;
        signal fr_pix_n : natural range 0 to 2047 := 0;
        signal fr_line : natural range 0 to 2047 := 0;
        signal fr_line_n : natural range 0 to 2047 := 0;
        signal fr_mark : std_logic;
    begin
        process(clk_vid)
            variable lines : natural range 0 to 2047;
        begin
            if rising_edge(clk_vid) then
                -- Replica of the scan doubler divider (ce_x1 at fr_div = 1).
                fr_hs_d <= sd_hs_n;
                if fr_hs_d = '1' and sd_hs_n = '0' then
                    fr_div <= "00";
                else
                    fr_div <= fr_div + 1;
                end if;
                if fr_div = "01" then
                    if sd_blank = '0' then
                        if fr_pix < 2047 then
                            fr_pix <= fr_pix + 1;
                        end if;
                        fr_lit <= '1';
                    else
                        -- First blank sample after displayed ones: end of a line.
                        lines := fr_line;
                        if fr_lit = '1' then
                            fr_pix_n <= fr_pix;
                            if lines < 2047 then
                                lines := lines + 1;
                            end if;
                        end if;
                        if sd_vblank = '1' and lines /= 0 then
                            fr_line_n <= lines;
                            lines := 0;
                        end if;
                        fr_line <= lines;
                        fr_pix <= 0;
                        fr_lit <= '0';
                    end if;
                end if;
            end if;
        end process;

        fr_mark <= '1' when fr_on_s = '1' and sd_blank = '0' and (fr_pix = 0 or
            fr_pix + 1 = fr_pix_n or fr_line = 0 or fr_line + 1 = fr_line_n) else '0';
        fr_r <= (others => '1') when fr_mark = '1' else sd_r;
        fr_g <= (others => '1') when fr_mark = '1' else sd_g;
        fr_b <= (others => '1') when fr_mark = '1' else sd_b;
    end block;

    -- Scanlines with sw14 down (default on): alternate lines at 50 % brightness (31 kHz
    -- output only). sw14 up: off.
    scanlines <= "10" when sw(14) = '0' else "00";

    dblscan : entity work.scandoubler
    port map (
        clk_sys => clk_vid,
        scanlines => scanlines,
        r_in => fr_r,
        g_in => fr_g,
        b_in => fr_b,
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
                vga_r <= fr_r(5 downto 2);
                vga_g <= fr_g(5 downto 2);
                vga_b <= fr_b(5 downto 2);
                hsync <= sd_hs_n and sd_vs_n; -- composite sync, active low
                vsync <= '1';
            end if;
        end if;
    end process;

    ---------------------------------------------------------------------------
    -- PS/2: 2-FF synchronizers. Keyboard, or on a PS2_MOUSE port keyboard and mouse
    -- host selected by mouse_sw ('1' mouse, '0' keyboard, SPEC.md section 11).
    process(clk_sys)
    begin
        if rising_edge(clk_sys) then
            ps2_clk_meta <= ps2_clk;
            ps2_clk_s <= ps2_clk_meta;
            ps2_dat_meta <= ps2_dat;
            ps2_dat_s <= ps2_dat_meta;
        end if;
    end process;

    -- Keyboard lines idle in mouse mode, so mouse packets are not decoded as keys.
    kbd_clk_i <= ps2_clk_s when (not PS2_MOUSE) or (mouse_sw = '0') else '1';
    kbd_dat_i <= ps2_dat_s when (not PS2_MOUSE) or (mouse_sw = '0') else '1';

    keyboard : entity work.io_ps2_keyboard
    generic map (
        TIMEOUT_TICKS => KBD_TIMEOUT
    )
    port map (
        clk => clk_sys,
        kbd_clk => kbd_clk_i,
        kbd_dat => kbd_dat_i,
        interrupt => kbd_intr,
        scancode => kbd_scancode
    );

    joystick : entity work.kbd_joystick
    port map (
        clk => clk_sys,
        kbdint => kbd_intr,
        kbdscancode => kbd_scancode,
        joy_BBBBFRLDU => kbd_joy_raw,
        fn_pulse => kbd_fn_pulse_raw,
        fn_toggle => kbd_fn_toggle_raw
    );

    kbd_joy <= kbd_joy_raw when (not PS2_MOUSE) or (mouse_sw = '0')
        else (others => '0');
    kbd_fn_pulse <= kbd_fn_pulse_raw when (not PS2_MOUSE) or (mouse_sw = '0')
        else (others => '0');
    kbd_fn_toggle <= kbd_fn_toggle_raw when (not PS2_MOUSE) or (mouse_sw = '0')
        else (others => '0');
    -- Third button on the keyboard: Space, X, Left Ctrl (mouse ports, keyboard mode).
    kbd_btn <= kbd_joy_raw(9) & kbd_joy_raw(8) & kbd_joy_raw(4)
        when (not PS2_MOUSE) or (mouse_sw = '0') else "000";

    m_rst <= rst or not mouse_sw;

    mouse_gen : if PS2_MOUSE generate
        ps2_mouse : entity work.basys3_ps2_mouse
        generic map (
            SYS_MHZ => SYS_MHZ
        )
        port map (
            clk => clk_sys,
            reset => m_rst,
            ps2_clk => ps2_clk_s,
            ps2_dat => ps2_dat_s,
            ps2_clk_oe => m_clk_oe,
            ps2_dat_oe => m_dat_oe,
            mouse => m_mouse
        );
    end generate;

    no_mouse : if not PS2_MOUSE generate
        m_clk_oe <= '0';
        m_dat_oe <= '0';
        m_mouse <= (others => '0');
    end generate;

    ps2_clk_oe <= m_clk_oe when PS2_MOUSE and (mouse_sw = '1') else '0';
    ps2_dat_oe <= m_dat_oe when PS2_MOUSE and (mouse_sw = '1') else '0';
    mouse <= m_mouse when PS2_MOUSE and (mouse_sw = '1') else (others => '0');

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
    -- Audio: 1-bit delta-sigma DAC to the PmodAMP2. Signed input to offset binary,
    -- left-justified to 16 bits, then the gain stage (SPEC.md section 19.1). The DAC
    -- is 16 bits wide for all ports.
    assert AUDIO_GAIN >= -24 and AUDIO_GAIN <= 12 and AUDIO_GAIN mod 3 = 0
        report "AUDIO_GAIN: multiple of 3, -24 to +12" severity failure;

    dac_in <= (not audio(AUDIO_BITS - 1)) & audio(AUDIO_BITS - 2 downto 0)
        when AUDIO_SIGNED else audio;

    u_dac : entity work.dac
    generic map (
        msbi_g => 15
    )
    port map (
        clk_i => clk_sys,
        res_n_i => '1',
        dac_i => std_logic_vector(gain_y),
        dac_o => audio_pwm
    );

    JA(0) <= audio_pwm;
    JA(1) <= '1'; -- PmodAMP2 GAIN (JA2), active low: fixed low gain
    JA(2) <= '0';
    JA(3) <= not sw(15); -- PmodAMP2 SHUTD (JA4), active low: sw15 up = audio off

    ---------------------------------------------------------------------------
    -- Audio level meter (SPEC.md section 18). F8 cycles off, peak, average. Level:
    -- the gain stage output, distance from the DC level (15 bits, saturated). DC
    -- level: running mean of the input left-justified to 16 bits, time constant 16384
    -- samples, loaded with the input at reset. One sample every 512 clk_sys cycles. Peak: held, cleared
    -- by F8 and reset.
    -- Average: mean over 65536 samples. LEDs: a bar, about 3 dB per LED, 16 LEDs at
    -- -2.5 dBFS and above, 1 LED at -48 dBFS. Without a keyboard (PS2_MOUSE) it
    -- stays off.
    mtr_wide : if AUDIO_BITS >= 16 generate
        mtr_x16 <= unsigned(dac_in(AUDIO_BITS - 1 downto AUDIO_BITS - 16));
    end generate;
    mtr_narrow : if AUDIO_BITS < 16 generate
        mtr_x16 <= shift_left(resize(unsigned(dac_in), 16), 16 - AUDIO_BITS);
    end generate;

    process(clk_sys)
        variable d : signed(16 downto 0);
        variable q : signed(19 downto 0);
        variable y : signed(19 downto 0);
        variable yd : signed(16 downto 0);
        variable mag : unsigned(16 downto 0);
        variable lvl : unsigned(14 downto 0);
        variable sum : unsigned(30 downto 0);
        variable val : unsigned(14 downto 0);
        variable idx : integer range 0 to 29;
        variable n : integer range 0 to 16;
    begin
        if rising_edge(clk_sys) then
            mtr_key_r <= kbd_fn_pulse(7);
            -- Distance of the input from the DC level, mtr_dc = DC level x 2^14.
            d := signed('0' & mtr_x16) - signed('0' & mtr_dc(29 downto 14));
            -- Gain stage, 2 stages: y = DC + m x d / 64, saturated to 16 bits. At
            -- m = 64, y = x.
            gain_prod <= d * signed('0' & to_unsigned(GAIN_M(gain_idx), 8));
            gain_dc <= mtr_dc(29 downto 14);
            q := resize(shift_right(gain_prod, 6), 20);
            y := signed(resize(gain_dc, 20)) + q;
            if y < 0 then
                gain_y <= (others => '0');
            elsif y > 65535 then
                gain_y <= (others => '1');
            else
                gain_y <= unsigned(y(15 downto 0));
            end if;
            -- Volume keys F6/F7: one step per press, kept over reset.
            gain_key_r <= kbd_fn_pulse(6 downto 5);
            if kbd_fn_pulse(5) = '1' and gain_key_r(0) = '0' then
                if gain_idx > 0 then
                    gain_idx <= gain_idx - 1;
                end if;
                gain_show <= SYS_MHZ * 1000000;
            elsif kbd_fn_pulse(6) = '1' and gain_key_r(1) = '0' then
                if gain_idx < 12 then
                    gain_idx <= gain_idx + 1;
                end if;
                gain_show <= SYS_MHZ * 1000000;
            elsif gain_show /= 0 then
                gain_show <= gain_show - 1;
            end if;
            for i in 0 to 15 loop
                if i <= gain_idx then
                    gain_led(i) <= '1';
                else
                    gain_led(i) <= '0';
                end if;
            end loop;
            -- Meter level: the output distance from the DC level (after the gain).
            yd := signed('0' & gain_y) - signed('0' & gain_dc);
            mag := unsigned(abs yd);
            if mag(16 downto 15) /= "00" then
                lvl := (others => '1');
            else
                lvl := mag(14 downto 0);
            end if;
            mtr_div <= mtr_div + 1;
            if mtr_div = 0 then
                mtr_dc <= unsigned(signed(mtr_dc) + resize(d, 30));
                if lvl > mtr_peak then
                    mtr_peak <= lvl;
                end if;
                sum := mtr_acc + lvl;
                mtr_cnt <= mtr_cnt + 1;
                if mtr_cnt = x"FFFF" then
                    mtr_avg <= sum(30 downto 16);
                    mtr_acc <= (others => '0');
                else
                    mtr_acc <= sum;
                end if;
            end if;
            if kbd_fn_pulse(7) = '1' and mtr_key_r = '0' then
                if mtr_mode = 2 then
                    mtr_mode <= "00";
                else
                    mtr_mode <= mtr_mode + 1;
                end if;
                mtr_peak <= (others => '0');
            end if;
            if rst = '1' then
                mtr_dc <= mtr_x16 & "00000000000000";
                mtr_peak <= (others => '0');
                mtr_acc <= (others => '0');
                mtr_cnt <= (others => '0');
            end if;
            -- Bar: idx = 2 x (MSB position) + the next bit, about 3 dB per step.
            if mtr_mode = 1 then
                val := mtr_peak;
            else
                val := mtr_avg;
            end if;
            idx := 0;
            for i in 1 to 14 loop
                if val(i) = '1' then
                    if val(i - 1) = '1' then
                        idx := 2 * i + 1;
                    else
                        idx := 2 * i;
                    end if;
                end if;
            end loop;
            if idx > 13 then
                n := idx - 13;
            else
                n := 0;
            end if;
            for i in 0 to 15 loop
                if i < n then
                    mtr_led(i) <= '1';
                else
                    mtr_led(i) <= '0';
                end if;
            end loop;
        end if;
    end process;

    -- After F6/F7 for 1 s: the volume setting, index + 1 LEDs (0 dB: 9 LEDs).
    led <= gain_led when gain_show /= 0 else
           mtr_led when mtr_mode /= 0 else
           led_in when LED_EXT else (others => '0');

end struct;
