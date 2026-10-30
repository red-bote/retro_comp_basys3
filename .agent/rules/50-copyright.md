# Copyright and firmware

- Machine firmware (roms) is the original manufacturers' copyrighted content in almost
  every case. It is never provided, committed, uploaded or distributed by these projects.
- Anything derived from roms is equally excluded: generated PROM VHDL, memory init files,
  bitstreams built with them, extracted rom images.
- Users supply their own romsets (`ROMDIR`, default `~/roms`); build scripts read them in
  place and write derived files only to gitignored locations.
- Upstream FPGA sources keep their own license terms (e.g. "educational use only, do not
  redistribute synthesized files with roms"); the port's MIT license covers only the
  port's own files and changes.
- Agents read romsets only to identify files (names, hashes); they do not copy rom content
  into tracked files, documents or messages.
