function table = ss_compare_detectors_table(results, snrIdx)
%SS_COMPARE_DETECTORS_TABLE Generate comparison table at specific SNR.
%
% Returns table with Pd, CI, Pfa, threshold for each detector.

    nDet = numel(results.detectorNames);
    table = struct();
    table.detector = results.detectorNames;
    table.Pd = results.detectionProbability(:, snrIdx)';
    table.PdCI95_lower = results.detectionCI95.lower(:, snrIdx)';
    table.PdCI95_upper = results.detectionCI95.upper(:, snrIdx)';
    table.Pfa = results.falseAlarmProbability';
    table.PfaCI95_lower = results.falseAlarmCI95.lower';
    table.PfaCI95_upper = results.falseAlarmCI95.upper';
    table.threshold = results.thresholds';
    table.snrDb = results.snrDb(snrIdx);
end