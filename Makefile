MADS ?= mads
PYTHON ?= python3
EMULATOR ?= atari800
EMUFLAGS ?= -xl -pal -nobasic -run

.PHONY: all game designs run test
all: game

game:
	"$(MADS)" tetris.asm -o:tetris.xex -t:tetris.lab

designs:
	cd design && for name in design design2 design3 design4; do \
		"$(MADS)" "$$name.asm" "-o:$$name.xex" || exit $$?; \
	done

run: game
	"$(EMULATOR)" $(EMUFLAGS) tetris.xex

test: game
	"$(PYTHON)" tools/run_tests.py
