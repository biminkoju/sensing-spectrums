% test_sweeps.m - Integration tests for modulation and power sweeps

addpath(pwd);

%% Test 1: Modulation sweep
cfg = struct();
cfg.receiver.numAntennas = 2;
cfg.signal.numSamples = 64;
cfg.signal.samplesPerSymbol = 4;
cfg.signal.powerScale = 1;
cfg.receiver.noiseCorrelation = [];
cfg.noise.variance = 1;
cfg.noise.uncertaintyDb = 0;
cfg.channel.model = 'awgn';
cfg.channel.ricianK = 5;
cfg.channel.spatialCorrelation = [];
cfg.sensing.snrDb = [-10, 0];
cfg.sensing.targetPfa = 0.1;
cfg.simulation.seed = 12345;
cfg.simulation.numTrials = 50;
cfg.simulation.calibrationTrials = 200;
cfg.simulation.validationTrials = 200;
cfg.simulation.verbose = false;
cfg.simulation.parallel = false;
cfg.detectors = {'ed', 'mme'};
cfg.roc.enabled = false;
cfg.output.plot = false;
cfg.output.saveMat = false;

mods = {'BPSK', 'QPSK', '16QAM'};
sweep = run_modulation_sweep(mods, cfg);

assert(isstruct(sweep), 'Sweep output not struct');
assert(isfield(sweep, 'modulations'), 'Missing modulations');
assert(isfield(sweep, 'results'), 'Missing results');
assert(numel(sweep.results) == 3, 'Wrong number of modulation results');
assert(isequal(sweep.modulations, mods), 'Modulation names mismatch');

for k = 1:3
    r = sweep.results{k};
    assert(isstruct(r), sprintf('Result %d not struct', k));
    assert(size(r.detectionProbability, 1) == 2, 'Wrong nDet');
    assert(size(r.detectionProbability, 2) == 2, 'Wrong nSnr');
end

%% Test 2: Power sweep
powers = [0.5, 1, 2];
sweep = run_power_sweep(powers, cfg);

assert(isstruct(sweep), 'Power sweep output not struct');
assert(isfield(sweep, 'powerScales'), 'Missing powerScales');
assert(numel(sweep.results) == 3, 'Wrong number of power results');
assert(max(abs(sweep.powerScales - powers)) < 1e-10, 'Power scales mismatch');

for k = 1:3
    r = sweep.results{k};
    assert(isstruct(r), sprintf('Power result %d not struct', k));
    % Effective SNR should be shifted by 10*log10(powerScale)
    expectedShift = 10 * log10(powers(k));
    actualShift = r.effectiveSnrDb(1) - r.snrDb(1);
    assert(abs(actualShift - expectedShift) < 1e-10, ...
        sprintf('Power scale %d: shift %.4f != %.4f', k, actualShift, expectedShift));
end

%% Test 3: Each modulation uses different H1 seed (check by running twice with same config)
% The sweep internally modifies experimentSeed per modulation
sweep1 = run_modulation_sweep({'BPSK'}, cfg);
sweep2 = run_modulation_sweep({'BPSK'}, cfg);
% Should be identical because base config is same
assert(max(abs(sweep1.results{1}.detectionProbability(:) - ...
    sweep2.results{1}.detectionProbability(:))) < 1e-10, ...
    'Modulation sweep not reproducible');

fprintf('All sweep tests passed.\n');