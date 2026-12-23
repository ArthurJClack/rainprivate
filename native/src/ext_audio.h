// Sound made by another library, for the engine voice to play in place of its own exhaust: Engine
// Simulator itself (native_es/, the "ultra" live engine). One writer thread there, one reader (the
// audio thread, synth.cpp `gen_engine`). The block is static in the library that writes it and is
// never freed, so the address handed over (`SbrEngineSim.ext_address()` ->
// `SbrSynthStream.set_external()`) stays good for the life of the game.
#pragma once
#include <atomic>
#include <cstdint>

namespace sbr {

constexpr int EXT_LEN = 1 << 15; // samples at 44.1 kHz, mono
constexpr uint32_t EXT_MAGIC = 0x53425245;

struct ExtAudio {
	uint32_t magic = EXT_MAGIC;
	float ring[EXT_LEN];
	std::atomic<uint32_t> wpos{ 0 }, rpos{ 0 };
	std::atomic<int> live{ 0 }; // 1 while the writer is making sound
	std::atomic<int> underruns{ 0 }; // times the reader found it empty while live
};

} // namespace sbr
