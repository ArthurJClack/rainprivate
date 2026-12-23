# Third-party code and data in sbr_native

## Engine Simulator (engine-sim)

https://github.com/ange-yaghi/engine-sim

Used in `src/synth.cpp` / `src/synth.h` (the engine voice's audio chain: jitter filter, DC filter,
derivative mix, air noise on the flow, impulse response convolution and leveller are ported from
its `Synthesizer`) and `src/ir.gen.h` (exhaust impulse responses from its `es/sound-library`,
written by `gen_ir.py`). The exhaust pulse tables in `assets/audio/engines/*/pulses.json` are that program's output too (`tools/engine_sim_renderer --pulses 1`). The game's recorded engine loops are rendered with the same program
(`tools/engine_sim_renderer`).

The second library, `addons/sbr_engine_sim` (`native_es/`), is Engine Simulator itself with its
submodules (piranha, simple-2d-constraint-solver, csv-io: same author, same licence), built from
source; `addons/sbr_engine_sim/es_data.zip` holds its script library, impulse responses and engine
scripts (and its LICENSE).

    MIT License

    Copyright 2022 AngeTheGreat (Ange Yaghi)

    Permission is hereby granted, free of charge, to any person obtaining a copy of this software
    and associated documentation files (the "Software"), to deal in the Software without
    restriction, including without limitation the rights to use, copy, modify, merge, publish,
    distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
    Software is furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all copies or
    substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
    BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
    NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
    DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
