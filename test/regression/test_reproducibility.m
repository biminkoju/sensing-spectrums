% test_reproducibility.m - Regression tests for bitwise reproducibility

addpath(pwd);

%% Test 1: Fixed seed produces identical results across runs
cfg = struct();
cfg.signal.modulation = 'QPSK';
cfg.signal.numSamples = 128;
cfg.signal.samplesPerSymbol = 4;
cfg.signal.powerScale = 1;
cfg.signal.customGenerator = [];
cfg.receiver.numAntennas = 4;
cfg.receiver.noiseCorrelation = [];
cfg.noise.variance = 1;
cfg.noise.uncertaintyDb = 0;
cfg.channel.model = 'awgn';
cfg.channel.ricianK = 5;
cfg.channel.spatialCorrelation = [];
cfg.sensing.snrDb = -20:2:0;
cfg.sensing.targetPfa = 0.1;
cfg.simulation.seed = 42;
cfg.simulation.numTrials = 100;
cfg.simulation.calibrationTrials = 500;
cfg.simulation.validationTrials = 500;
cfg.simulation.verbose = false;
cfg.simulation.parallel = false;
cfg.detectors = {'ed', 'mme'};
cfg.roc.enabled = true;
cfg.roc.snrDb = 0;
cfg.roc.pfaGrid = logspace(-3, -1, 10);
cfg.output.plot = false;
cfg.output.saveMat = false;

% Run 1
rng(cfg.simulation.seed, 'twister');
results1 = run_spectrum_sensing(cfg);

% Run 2 (fresh workspace simulation)
rng(cfg.simulation.seed, 'twister');
results2 = run_spectrum_sensing(cfg);

%% Test 2: Bitwise identical
assert(max(abs(results1.detectionProbability(:) - results2.detectionProbability(:))) == 0, ...
    'Pd not bitwise identical');
assert(max(abs(results1.falseAlarmProbability(:) - results2.falseAlarmProbability(:))) == 0, ...
    'Pfa not bitwise identical');
assert(max(abs(results1.thresholds(:) - results2.thresholds(:))) == 0, ...
    'Thresholds not bitwise identical');
assert(max(abs(results1.detectionCI95.lower(:) - results2.detectionCI95.lower(:))) == 0, ...
    'Pd CI lower not bitwise identical');
assert(max(abs(results1.detectionCI95.upper(:) - results2.detectionCI95.upper(:))) == 0, ...
    'Pd CI upper not bitwise identical');
assert(max(abs(results1.falseAlarmCI95.lower(:) - results2.falseAlarmCI95.lower(:))) == 0, ...
    'Pfa CI lower not bitwise identical');
assert(max(abs(results1.falseAlarmCI95.upper(:) - results2.falseAlarmCI95.upper(:))) == 0, ...
    'Pfa CI upper not bitwise identical');

%% Test 3: ROC bitwise identical
if ~isempty(results1.roc)
    assert(max(abs(results1.roc.pfaActual(:) - results2.roc.pfaActual(:))) == 0, ...
        'ROC Pfa not bitwise identical');
    assert(max(abs(results1.roc.pd(:) - results2.roc.pd(:))) == 0, ...
        'ROC Pd not bitwise identical');
    assert(max(abs(results1.roc.thresholds(:) - results2.roc.thresholds(:))) == 0, ...
        'ROC thresholds not bitwise identical');
end

%% Test 4: Modulation sweep reproducibility
cfg2 = cfg;
cfg2.simulation.numTrials = 50;
cfg2.simulation.calibrationTrials = 200;
cfg2.simulation.validationTrials = 200;
mods = {'BPSK', 'QPSK'};

rng(cfg2.simulation.seed, 'twister');
sweep1 = run_modulation_sweep(mods, cfg2);

rng(cfg2.simulation.seed, 'twister');
sweep2 = run_modulation_sweep(mods, cfg2);

for k = 1:numel(mods)
    assert(max(abs(sweep1.results{k}.detectionProbability(:) - ...
        sweep2.results{k}.detectionProbability(:))) == 0, ...
        sprintf('Mod sweep %d not reproducible', k));
end

%% Test 5: Power sweep reproducibility
powers = [0.5, 1, 2];

rng(cfg2.simulation.seed, 'twister');
sweep1 = run_power_sweep(powers, cfg2);

rng(cfg2.simulation.seed, 'twister');
sweep2 = run_power_sweep(powers, cfg2);

for k = 1:numel(powers)
    assert(max(abs(sweep1.results{k}.detectionProbability(:) - ...
        sweep2.results{k}.detectionProbability(:))) == 0, ...
        sprintf('Power sweep %d not reproducible', k));
end

fprintf('All reproducibility tests passed.\n');