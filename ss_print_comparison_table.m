function ss_print_comparison_table(table)
%SS_PRINT_COMPARISON_TABLE Pretty print detector comparison.

    fprintf('\nDetector Comparison at %.1f dB SNR\n', table.snrDb);
    fprintf('================================================================================\n');
    fprintf('%-12s %8s %12s %8s %12s %10s\n', ...
        'Detector', 'Pd', 'Pd 95% CI', 'Pfa', 'Pfa 95% CI', 'Threshold');
    fprintf('--------------------------------------------------------------------------------\n');
    for i = 1:numel(table.detector)
        fprintf('%-12s %8.4f [%6.4f %6.4f] %8.4f [%6.4f %6.4f] %10.4f\n', ...
            table.detector{i}, table.Pd(i), ...
            table.PdCI95_lower(i), table.PdCI95_upper(i), ...
            table.Pfa(i), table.PfaCI95_lower(i), table.PfaCI95_upper(i), ...
            table.threshold(i));
    end
    fprintf('================================================================================\n');
end