---------------------------------------------------------------------------------
-- Basys 3 shell package: helpers for the port tops of the MiSTer-devel ports.
-- See forks/shell/SPEC.md in retro_comp_basys3.
---------------------------------------------------------------------------------
-- License: MIT (see LICENSE)
---------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

package basys3_shell_pkg is
    function to_sl(b : boolean) return std_logic;
    -- Colour to 6 bits by bit replication (3 bits: abcabc, 2 bits: ababab).
    function expand6(v : std_logic_vector) return std_logic_vector;
end package;

package body basys3_shell_pkg is
    function to_sl(b : boolean) return std_logic is
    begin
        if b then
            return '1';
        else
            return '0';
        end if;
    end function;

    function expand6(v : std_logic_vector) return std_logic_vector is
        constant n : natural := v'length;
        variable x : std_logic_vector(n - 1 downto 0) := v;
        variable r : std_logic_vector(5 downto 0);
    begin
        for i in 0 to 5 loop
            r(5 - i) := x(n - 1 - (i mod n));
        end loop;
        return r;
    end function;
end package body;
