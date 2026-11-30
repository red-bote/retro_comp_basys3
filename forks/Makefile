# Dev targets for Basys 3 forks (forks/SPEC.md section 5).
#
# Usage: make <target> FORK=<path to the fork working tree> [META=<forks/user/repo>]
# The fork itself only carries the user targets (roms, bitstream, load).

T := tools/dev

.PHONY: help fetch normalize patch project port diffs check corepatch gowin quartus metrics elab audit build-all

help:
	@echo "Dev targets (FORK=<path to fork> required):"
	@echo "  fetch      download ZIP_URL to <META>/dloads/ (ZIP_SHA256 checked)"
	@echo "  normalize  normalize the upstream files the patches modify (line endings, VHDL tabs)"
	@echo "  patch      apply <META>/patches/*.patch in FORK"
	@echo "  project    regenerate the Vivado project in FORK (overwrites; commit first)"
	@echo "  port       fetch, normalize, patch, project: fresh upstream clone to buildable tree"
	@echo "  diffs      regenerate <META>/basys3/*.patch from the project in FORK"
	@echo "  check      regenerate a /tmp copy of FORK and compare (no writes to FORK)"
	@echo "  corepatch  FILE=<path in FORK> TOPIC=<name>: write <META>/patches/<TOPIC>.patch"
	@echo "  gowin      build the original Gowin project of FORK in /tmp (GW_SH=<gw_sh>)"
	@echo "  quartus    build the original Quartus project of FORK in /tmp (REF=<git ref>, QUARTUS_SH=<path>)"
	@echo "  metrics    append the last Vivado build figures to <META>/metrics.csv (NOTE=<text>)"
	@echo "  elab       compile and elaborate the Basys 3 project in /tmp (xvlog/xvhdl/xelab)"
	@echo "             GENERICS=\"<NAME=value> ...\": top-level generics (build variants)"
	@echo "  audit      list VHDL inputs with defaults left unconnected by Verilog/SV instances"
	@echo "             (Vivado ties them to 0, CHECK: default not 0)"
	@echo "All forks of one owner (no FORK):"
	@echo "  build-all  DEST=<dir> [OWNER=MiSTer-devel] [SETS=\"<repo>=<set> ...\"] [FORCE=1]:"
	@echo "             clone and port missing trees <DEST>/<repo>, then make roms bitstream"
	@echo "             in each whose bitstream is missing or out of date (FORCE=1: all)"
	@echo "Order: fetch, project (first time), edit in FORK, diffs, check (forks/SPEC.md 5.1)."
	@echo "project refuses to replace an existing .xpr while basys3 patches are missing (FORCE=1)."

VARS := fetch normalize patch project port diffs check corepatch gowin quartus metrics elab audit
$(VARS): export FORK := $(FORK)
$(VARS): export META := $(META)
corepatch: export FILE := $(FILE)
corepatch: export TOPIC := $(TOPIC)
project port build-all: export FORCE := $(FORCE)
gowin: export GW_SH := $(GW_SH)
quartus: export REF := $(REF)
quartus: export QUARTUS_SH := $(QUARTUS_SH)
metrics: export NOTE := $(NOTE)
elab: export GENERICS := $(GENERICS)
build-all: export DEST := $(DEST)
build-all: export OWNER := $(OWNER)
build-all: export SETS := $(SETS)

fetch:
	$(T)/fetch.sh

normalize:
	$(T)/normalize.sh

patch:
	$(T)/apply_patches.sh

project:
	$(T)/project.sh

port:
	$(T)/fetch.sh
	$(T)/normalize.sh
	$(T)/apply_patches.sh
	$(T)/project.sh

diffs:
	$(T)/diffs.sh

check:
	$(T)/check.sh

corepatch:
	$(T)/corepatch.sh

gowin:
	$(T)/gowin.sh

quartus:
	$(T)/quartus.sh

metrics:
	$(T)/metrics.sh

elab:
	$(T)/elab.sh

audit:
	$(T)/audit.sh

build-all:
	$(T)/build_all.sh
