# Phase 2: Realistic RF Impairments

This document describes the modular RF impairment system added in Phase 2. All impairments are **disabled by default** so the framework can run an ideal (AWGN-only) baseline and then progressively add realistic effects for apples-to-apples comparison.

## Overview

Impairments live in `cfg.impairments`, a struct with four sub-structs:

| Sub-struct | Controls | File | Default |
|------------|----------|------|---------|
| `cfo` | Carrier frequency offset | `ss_receive_signal.m` | disabled |
| `phaseNoise` | Oscillator phase noise (Wiener process) | `ss_receive_signal.m` | disabled |
| `timingOffset` | Fractional symbol timing offset | `ss_receive_signal.m` | disabled |
| `freqSelective` | Frequency-selective fading (FIR channel) | `ss_receive_signal.m` | disabled |

Configuration defaults live in `ss_default_config.m`.

---

## cfg.impairments.cfo

Carrier frequency offset rotates the baseband signal by a random offset constant for the whole trial.

```matlab
cfg.impairments.cfo.enabled = true;       % enable/disable
cfg.impairments.cfo.maxOffsetHz = 5000;   % max |offset| in Hz
cfg.impairments.cfo.sampleRate = 1e6;     % samples/sec
```

Implementation: `cfoHz = (rand*2-1) * maxOffsetHz` drawn once per trial, then applied as

```
signalMatrix = signalMatrix .* exp(1i * 2 * pi * cfoHz * t)
```

where `t = (0:nSamples-1) / sampleRate`.

**Test:** `test/unit/test_ss_receive_signal_impairments.m` Test 2 — verifies adjacent-sample phase rotation is non-zero.

---

## cfg.impairments.phaseNoise

Phase noise modeled as a Wiener process (random walk). Per-antenna phase evolves as

```
phi[n] = phi[n-1] + sqrt(phaseVar) * randn
phaseVar = 2 * pi * linewidthHz / sampleRate
```

```matlab
cfg.impairments.phaseNoise.enabled = true;
cfg.impairments.phaseNoise.linewidthHz = 1000;  % Hz
cfg.impairments.phaseNoise.sampleRate = 1e6;
```

**Test:** Test 4 — verifies phase variation std > 0.01 rad when enabled; Test 3 verifies output unchanged when disabled.

---

## cfg.impairments.timingOffset

Fractional sample delay applied via linear interpolation. Offset drawn once per trial:

```
timingOffset = (rand*2-1) * maxOffsetSamples
```

```matlab
cfg.impairments.timingOffset.enabled = true;
cfg.impairments.timingOffset.maxOffsetSamples = 2;  % samples
```

**Test:** Test 6 — verifies signal changes when enabled; Test 5 verifies unchanged when disabled.

---

## cfg.impairments.freqSelective

Frequency-selective fading modeled as a per-antenna FIR filter with configurable taps, delays, and power delay profile (PDP).

```matlab
cfg.impairments.freqSelective.enabled = true;
cfg.impairments.freqSelective.taps = [1, 0.5];
cfg.impairments.freqSelective.delays = [0, 1];
cfg.impairments.freqSelective.pdpDb = [0, -3];
```

PDP is normalized to unit power. Each tap gets independent Rayleigh gain scaled by `sqrt(pdpLinear)`.

**Test:** Test 8 — verifies output changes when enabled; Test 7 verifies unchanged when disabled.

---

## Pulse shaping

Raised-cosine / root-raised-cosine filtering lives in `ss_rrc_pulse.m` and `ss_apply_pulse_shaping.m`, not in the impairments block.

```matlab
cfg.signal.pulseShaping.enabled = true;
cfg.signal.pulseShaping.type = 'rrc';   % 'rrc' or 'rect'
cfg.signal.pulseShaping.rolloff = 0.35;
cfg.signal.pulseShaping.span = 6;
```

**Test:** `test/unit/test_pulse_shaping.m` — unit energy, symmetry, correct length, rolloff 0/1 edge cases, invalid input rejection, disabled/enabled passthrough.

---

## Gray-coded QAM

`ss_gray_qam_symbols.m` generates Gray-coded square QAM constellations without the Communications Toolbox. Adjacent constellation points differ by exactly 1 bit.

Used by `ss_mod_qam.m` when `useGray = true`:

```matlab
x = ss_mod_qam(nSamples, sps, M, pulseConfig, true);
```

**Test:** `test/unit/test_gray_qam.m` — constellation power normalization, Gray adjacency, QPSK constant modulus, unique points, invalid QAM order rejection.

---

## Multi-condition sweep runner

`run_impairment_sweep.m` runs the full experiment under different channel conditions:

| Condition | Channel | Impairments | Noise uncertainty |
|-----------|---------|-------------|-------------------|
| `ideal` | AWGN | none | 0 dB |
| `awgn` | AWGN | none | 0 dB |
| `flat_fading` | Rayleigh | none | 0 dB |
| `fading_noise` | Rayleigh | none | 3 dB |
| `rf_impairments` | Rayleigh | CFO + phase noise + timing offset | 0 dB |
| `all` | all of the above | | |

```matlab
results = run_impairment_sweep('all');     % run all conditions
results = run_impairment_sweep('rf_impairments');  % one condition
```

Each condition prints a Pd comparison table at 0 dB SNR.

**Test:** `test/integration/test_impairment_sweep.m` — all conditions produce valid results with Pfa in range.

---

## Design decisions

1. **All impairments disabled by default.** `ss_default_config` sets `enabled = false` for every impairment. This keeps the existing ideal baseline bitwise-identical unless the user explicitly opts in.

2. **Per-trial randomization.** CFO offset, phase noise seed, timing offset, and channel taps are drawn once per trial inside `ss_run_experiment`'s Stage 3 loop (each call to `ss_receive_signal` gets a fresh draw).

3. **No Communications Toolbox dependency.** `bi2de` was replaced with manual bit-to-integer conversion (`sum(bits .* 2.^(...))`) so the code runs on stock Octave.

4. **Signal power = 1 before channel.** `ss_receive_signal` scales by `sqrt(snrLinear * powerScale)` — noise variance is no longer multiplied into signal power (bug fix from Phase 2 debugging).

---

## File map

| File | Purpose |
|------|---------|
| `ss_receive_signal.m` | Channel + impairments + AWGN |
| `ss_default_config.m` | Default impairment config (all disabled) |
| `ss_rrc_pulse.m` | RRC filter coefficients |
| `ss_apply_pulse_shaping.m` | Apply RRC/rect pulse shaping |
| `ss_generate_symbols.m` | Symbol generation (extracted from pulse shaping) |
| `ss_gray_qam_symbols.m` | Gray-coded QAM constellation |
| `ss_mod_qam.m` | QAM modulator with optional Gray + pulse shaping |
| `run_impairment_sweep.m` | Multi-condition sweep runner |
| `test/unit/test_ss_receive_signal_impairments.m` | Impairment unit tests |
| `test/unit/test_pulse_shaping.m` | Pulse shaping unit tests |
| `test/unit/test_gray_qam.m` | Gray QAM unit tests |
| `test/integration/test_impairment_sweep.m` | Integration test |

---

## Test results

```
18/18 passing
  13 unit tests     (test/unit/)
   4 integration tests (test/integration/)
   1 regression test  (test/regression/)
```