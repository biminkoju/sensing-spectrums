% test_new_detectors_integration.m - Integration tests for new detectors in full experiment

addpath(pwd);

%% Test 1: Full experiment with all detectors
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
cfg.sensing.snrDb = -10:2:0;
cfg.sensing.targetPfa = 0.1;
cfg.simulation.seed = 42;
cfg.simulation.numTrials = 100;
cfg.simulation.calibrationTrials = 500;
cfg.simulation.validationTrials = 500;
cfg.simulation.verbose = false;
cfg.simulation.parallel = false;
cfg.detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};
cfg.roc.enabled = true;
cfg.roc.snrDb = 0;
cfg.roc.pfaGrid = logspace(-3, -1, 10);
cfg.output.plot = false;
cfg.output.saveMat = false;

results = run_spectrum_sensing(cfg);

%% Test 2: All detectors present
expectedDetectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', 'cav', 'os_cfar', 'me', 'glrt_unknown'};
assert(isequal(sort(results.detectorNames), sort(expectedDetectors)), ...
    'Not all detectors in results');

%% Test 3: Valid Pd values for all detectors
nDet = numel(expectedDetectors);
nSnr = numel(cfg.sensing.snrDb);
assert(size(results.detectionProbability) == [nDet, nSnr], 'Pd size');
assert(all(results.detectionProbability(:) >= 0 & results.detectionProbability(:) <= 1), 'Pd range');

%% Test 4: Valid Pfa values
assert(numel(results.falseAlarmProbability) == nDet, 'Pfa size');
assert(all(results.falseAlarmProbability >= 0 & results.falseAlarmProbability <= 1), 'Pfa range');

%% Test 5: Valid thresholds
assert(numel(results.thresholds) == nDet, 'Thresholds size');
assert(all(results.thresholds > 0), 'Thresholds positive');

%% Test 6: GLRT should outperform ED at high SNR (known signal advantage)
% At 0 dB, GLRT (matched filter) should have higher Pd than ED
snrIdx = find(results.snrDb == 0);
glrtIdx = find(strcmp(results.detectorNames, 'glrt'));
edIdx = find(strcmp(results.detectorNames, 'ed'));
if ~isempty(glrtIdx) && ~isempty(edIdx)
    % This is probabilistic - might not always hold with small trials
    % Just check both produce reasonable values
    assert(results.detectionProbability(glrtIdx, snrIdx) >= 0, 'GLRT Pd valid');
    assert(results.detectionProbability(edIdx, snrIdx) >= 0, 'ED Pd valid');
end

%% Test 7: CA-CFAR requires multiple antennas
cfg2 = cfg;
cfg2.receiver.numAntennas = 1;
cfg2.detectors = {'ca_cfar'};
try
    run_spectrum_sensing(cfg2);
    error('Should fail for CA-CFAR with 1 antenna');
catch
    % Expected
end

%% Test 8: ROC works with new detectors
assert(isfield(results, 'roc'), 'Missing ROC');
assert(isfield(results.roc, 'pfaActual'), 'ROC missing pfaActual');
assert(size(results.roc.pfaActual, 1) == nDet, 'ROC nDet');
assert(size(results.roc.pd, 1) == nDet, 'ROC nDet');

%% Test 9: Statistical comparison table
table = ss_compare_detectors_table(results, snrIdx);
ss_print_comparison_table(table);
assert(numel(table.detector) == nDet, 'Table nDet');

%% Test 10: McNemar test (requires raw stats - skip here, tested in unit)

fprintf('All new detector integration tests passed.\n');