function smoke_test()
%SMOKE_TEST Small execution test for the complete framework.
% This checks software flow only. It is not a statistical validation run.

    cfg.signal.modulation = 'QPSK';
    cfg.signal.numSamples = 64;
    cfg.receiver.numAntennas = 2;
    cfg.sensing.snrDb = [-10 0];
    cfg.sensing.targetPfa = 0.1;
    cfg.simulation.seed = 101;
    cfg.simulation.numTrials = 25;
    cfg.simulation.calibrationTrials = 500;
    cfg.simulation.validationTrials = 500;
    cfg.simulation.verbose = false;
    cfg.detectors = {'ed', 'mme'};
    cfg.roc.enabled = true;
    cfg.output.plot = false;
    cfg.output.saveMat = false;

    result = run_spectrum_sensing(cfg);
    assert(isequal(size(result.detectionProbability), [2 2]));
    assert(numel(result.falseAlarmProbability) == 2);
    assert(all(result.thresholds > 0));
    assert(all(result.detectionProbability(:) >= 0));
    assert(all(result.detectionProbability(:) <= 1));
    fprintf('Smoke test passed.\n');
end
