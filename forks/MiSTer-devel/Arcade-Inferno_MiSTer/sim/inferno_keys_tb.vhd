-- Bench of inferno_keys.vhd (PORTING_SPEC.md section 3 F): PS/2 frames of make and release
-- codes at 12.5 kHz, outputs checked after each code. License: MIT.
--
-- Usage: compile io_ps2_keyboard.vhd, inferno_keys.vhd and this file with xvhdl, then
--   xelab inferno_keys_tb and xsim -R.

library ieee;
use ieee.std_logic_1164.all;

entity inferno_keys_tb is
end inferno_keys_tb;

architecture sim of inferno_keys_tb is

    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal reset   : std_logic := '1';
    signal ps2_clk : std_logic := '1';
    signal ps2_dat : std_logic := '1';
    signal run     : std_logic_vector(3 downto 0);
    signal aim     : std_logic_vector(3 downto 0);

begin

    clk <= not clk after 41.667 ns when not done else '0';

    dut : entity work.inferno_keys
    port map (clk => clk, reset => reset, ps2_clk => ps2_clk, ps2_dat => ps2_dat,
              run => run, aim => aim);

    process
        variable bad : natural := 0;

        procedure send(code : std_logic_vector(7 downto 0)) is
            variable frame  : std_logic_vector(10 downto 0);
            variable parity : std_logic := '1';
        begin
            for i in 0 to 7 loop parity := parity xor code(i); end loop;
            frame := '1' & parity & code & '0';
            for i in 0 to 10 loop
                ps2_dat <= frame(i);
                wait for 20 us;
                ps2_clk <= '0';
                wait for 40 us;
                ps2_clk <= '1';
                wait for 20 us;
            end loop;
            ps2_dat <= '1';
            wait for 1 ms;
        end procedure;

        procedure expect(r, a : std_logic_vector(3 downto 0); name : string) is
        begin
            if run /= r or aim /= a then
                bad := bad + 1;
                report "FAIL: " & name severity error;
            end if;
        end procedure;
    begin
        wait for 10 us;
        reset <= '0';
        wait for 1 ms;
        send(x"24"); expect("0001", "0000", "E");
        send(x"2B"); expect("1001", "0000", "E F");
        send(x"43"); expect("1001", "0001", "I");
        send(x"3B"); expect("1001", "0101", "I J");
        send(x"F0"); send(x"24"); expect("1000", "0101", "E released");
        send(x"F0"); send(x"43"); expect("1000", "0100", "I released");
        send(x"23"); send(x"1B"); expect("1110", "0100", "D S");
        send(x"42"); send(x"4B"); expect("1110", "1110", "K L");
        -- Arrow key with the E0 prefix: no change.
        send(x"E0"); send(x"75"); expect("1110", "1110", "arrow up");
        send(x"E0"); send(x"F0"); send(x"75"); expect("1110", "1110", "arrow up released");
        report "RESULT failures " & integer'image(bad);
        done <= true;
        wait;
    end process;

end sim;
