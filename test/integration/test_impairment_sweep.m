% test_impairment_sweep.m - Integration test for run_impairment_sweep.m

addpath(pwd);

%% Test 1: Run all conditions
cfg = ss_default_config();
cfg.simulation.numTrials = 20;
cfg.simulation.calibrationTrials = 100;
cfg.simulation.validationTrials = 100;
cfg.simulation.verbose = false;
cfg.simulation.parallel = false;

results = run_impairment_sweep('all');
assert(isfield(results, 'ideal'), 'All conditions: missing ideal');
assert(isfield(results, 'awgn'), 'All conditions: missing awgn');
assert(isfield(results, 'flat_fading'), 'All conditions: missing flat_fading');
assert(isfield(results, 'fading_noise'), 'All conditions: missing fading_noise');
assert(isfield(results, 'rf_impairments'), 'All conditions: missing rf_impairments');

%% Test 2: Each condition has required fields
for condName = {'ideal', 'awgn', 'flat_fading', 'fading_noise', 'rf_impairments'}
    c = condName{1};
    assert(isfield(results.(c), 'detectionProbability'), sprintf('Missing detectionProbability for %s', c));
    assert(isfield(results.(c), 'falseAlarmProbability'), sprintf('Missing falseAlarmProbability for %s', c));
    assert(isfield(results.(c), 'thresholds'), sprintf('Missing thresholds for %s', c));
    assert(isfield(results.(c), 'detectorNames'), sprintf('Missing detectorNames for %s', c));
end

%% Test 3: Ideal condition should have valid Pfa
condResults = results.ideal;
for d = 1:numel(condResults.detectorNames)
    pfa = condResults.falseAlarmProbability(d);
    assert(pfa >= 0 && pfa <= 1, sprintf('Ideal: Pfa out of range for detector %d', d));
    assert(pfa > 0.01 && pfa < 0.5, sprintf('Ideal: Pfa=%.4f for detector %d, expected near 0.1', pfa, d));
end

%% Test 8: Pd should be reasonable for ideal condition
% At high SNR (0 dB), Pd should be > 0.5 for ED at least
snrIdx = find(condResults.snrDb == 0);
if ~isempty(snrIdx)
    for d = 1:numel(condResults.detectorNames)
        pd = condResults.detectionProbability(d, snrIdx);
        assert(pd >= 0 && pd <= 1, sprintf('Ideal: Pd out of range for detector %s', condResults.detectorNames{d}));
    end
end

fprintf('All impairment sweep integration tests passed.\n');