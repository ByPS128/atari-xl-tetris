# Test display assets

The headless test machine loads the 1,024-byte character set in `altirra-font.bin` at $E000. It comes from Avery Lee's independently implemented Altirra OS. The game itself reads the running machine's character set and never embeds this file in the XEX.

The character font is copyright (C) 2008–2016 Avery Lee. Copying and distribution of this file, with or without modification, are permitted in any medium without royalty provided the copyright notice and this notice are preserved. This file is offered as-is, without any warranty. See the [upstream font declaration](https://github.com/atari800/atari800/blob/98cc2dc749867c9c7317a0271ba062a6c797f886/emuos/src/atarifont.inc), [original font bytes](https://github.com/atari800/atari800/blob/98cc2dc749867c9c7317a0271ba062a6c797f886/emuos/src/atarifont.bin), and [Altirra OS license](ALTIRRA-LICENSE.txt).

The RGB lookup table in `../DefaultPAL.pal` is the project's existing test palette. It is a 768-byte table of 256 RGB triples, used only when producing screenshots.
