% test_full_experiment.m - Integration test for complete experiment flow

addpath(pwd);

%% Test 1: Minimal experiment runs without error
cfg = struct();
cfg.signal.modulation = 'QPSK';
cfg.signal.numSamples = 64;
cfg.signal.samplesPerSymbol = 4;
cfg.signal.powerScale = 1;
cfg.signal.customGenerator = [];
cfg.receiver.numAntennas = 2;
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
cfg.roc.enabled = true;
cfg.roc.snrDb = 0;
cfg.roc.pfaGrid = logspace(-3, -1, 5);
cfg.output.plot = false;
cfg.output.saveMat = false;

results = run_spectrum_sensing(cfg);

%% Test 2: Output structure validation
assert(isstruct(results), 'Results not a struct');
assert(isfield(results, 'detectorNames'), 'Missing detectorNames');
assert(isfield(results, 'snrDb'), 'Missing snrDb');
assert(isfield(results, 'detectionProbability'), 'Missing detectionProbability');
assert(isfield(results, 'falseAlarmProbability'), 'Missing falseAlarmProbability');
assert(isfield(results, 'thresholds'), 'Missing thresholds');
assert(isfield(results, 'config'), 'Missing config');

%% Test 3: Dimensions
nDet = numel(cfg.detectors);
nSnr = numel(cfg.sensing.snrDb);
assert(size(results.detectionProbability) == [nDet, nSnr], ...
    sprintf('Pd size: %s != [%d %d]', mat2str(size(results.detectionProbability)), nDet, nSnr));
assert(numel(results.falseAlarmProbability) == nDet, 'Pfa size mismatch');
assert(numel(results.thresholds) == nDet, 'Thresholds size mismatch');

%% Test 4: Values in valid range
assert(all(results.detectionProbability(:) >= 0 & results.detectionProbability(:) <= 1), ...
    'Pd out of [0,1]');
assert(all(results.falseAlarmProbability >= 0 & results.falseAlarmProbability <= 1), ...
    'Pfa out of [0,1]');
assert(all(results.thresholds > 0), 'Thresholds not positive');

%% Test 5: ROC structure
assert(isfield(results, 'roc'), 'Missing ROC');
if ~isempty(results.roc)
    assert(isfield(results.roc, 'pfaActual'), 'ROC missing pfaActual');
    assert(isfield(results.roc, 'pd'), 'ROC missing pd');
    assert(isfield(results.roc, 'thresholds'), 'ROC missing thresholds');
end

%% Test 6: Confidence intervals
assert(isfield(results, 'detectionCI95'), 'Missing detectionCI95');
assert(isfield(results, 'falseAlarmCI95'), 'Missing falseAlarmCI95');
assert(all(results.detectionCI95.lower >= 0 & results.detectionCI95.upper <= 1), ...
    'Pd CI out of bounds');
assert(all(results.falseAlarmCI95.lower >= 0 & results.falseAlarmCI95.upper <= 1), ...
    'Pfa CI out of bounds');

%% Test 7: Effective SNR calculation
expectedEffective = cfg.sensing.snrDb + 10*log10(cfg.signal.powerScale);
assert(max(abs(results.effectiveSnrDb - expectedEffective)) < 1e-10, ...
    'Effective SNR mismatch');

%% Test 8: Reproducibility - same seed gives same results
results2 = run_spectrum_sensing(cfg);
assert(max(abs(results.detectionProbability(:) - results2.detectionProbability(:))) < 1e-10, ...
    'Non-reproducible results');
assert(max(abs(results.falseAlarmProbability(:) - results2.falseAlarmProbability(:))) < 1e-10, ...
    'Non-reproducible Pfa');

%% Test 9: All configured detectors present
assert(isequal(sort(results.detectorNames), sort(cfg.detectors)), ...
    'Detector names mismatch');

fprintf('All full experiment tests passed.\n');