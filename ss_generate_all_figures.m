function ss_generate_all_figures()
%SS_GENERATE_ALL_FIGURES Generate and save all comparison charts as PNG.
% Loads results/spectrum_sensing_results.mat and produces:
%   results/fig_pd_vs_snr.png         - Pd vs SNR for all detectors
%   results/fig_pfa_validation.png    - validated Pfa per detector
%   results/fig_roc.png               - ROC curves
%   results/fig_comparison_table.png  - comparison table at 0 dB
%   results/fig_pd_comparison.png     - Pd bar chart at 0 dB

    addpath(genpath(pwd));

    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    % Load results
    load(fullfile(figDir, 'spectrum_sensing_results.mat'));

    nDet = numel(results.detectorNames);
    nSnr = numel(results.snrDb);
    snrIdx0 = find(results.snrDb == 0);

    % Colors and markers
    colors = lines(nDet);
    markers = {'o','s','^','v','d','p','*','x','+','.'};

    % ==================================================================
    % Figure 1: Pd vs SNR for all detectors
    % ==================================================================
    figure('Name', 'Pd vs SNR', 'Visible', 'off');
    hold on; grid on;
    for d = 1:nDet
        plot(results.snrDb, results.detectionProbability(d, :), ...
            'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
            'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
    end
    xlabel('SNR (dB)');
    ylabel('Detection Probability, P_D');
    title(sprintf('P_D vs SNR (%s, %d antennas, %d samples)', ...
        results.config.signal.modulation, ...
        results.config.receiver.numAntennas, ...
        results.config.signal.numSamples));
    ylim([0 1.05]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pd_vs_snr.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure 2: Validated Pfa per detector (bar chart)
    % ==================================================================
    figure('Name', 'Pfa Validation', 'Visible', 'off');
    hold on; grid on;
    bars = bar(results.falseAlarmProbability);
    set(bars, 'FaceColor', [0.2 0.4 0.8], 'EdgeColor', [0 0 0]);
    hold on;
    plot([0.5 nDet+0.5], [results.targetPfa results.targetPfa], ...
        'r--', 'LineWidth', 2, 'DisplayName', 'Target Pfa');
    set(gca, 'XTick', 1:nDet, 'XTickLabel', results.detectorNames);
    xlabel('Detector');
    ylabel('Measured False-Alarm Probability, P_{FA}');
    title(sprintf('Independent Noise-Only P_{FA} Validation (target = %.3g)', ...
        results.targetPfa));
    ylim([0 max(0.5, max(results.falseAlarmProbability)*1.2)]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pfa_validation.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure 3: Pd at 0 dB SNR bar chart (comparison)
    % ==================================================================
    pd0 = results.detectionProbability(:, snrIdx0)';
    figure('Name', 'Pd at 0 dB SNR', 'Visible', 'off');
    hold on; grid on;
    bars = bar(pd0);
    set(bars, 'FaceColor', [0.2 0.6 0.4], 'EdgeColor', [0 0 0]);
    set(gca, 'XTick', 1:nDet, 'XTickLabel', results.detectorNames);
    xlabel('Detector');
    ylabel('Detection Probability, P_D (at 0 dB SNR)');
    title('Detector Comparison at 0 dB SNR');
    ylim([0 1.05]);
    print(fullfile(figDir, 'fig_pd_comparison.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure 4: ROC curves
    % ==================================================================
    if isfield(results, 'roc') && isfield(results.roc, 'pd') && ...
            ~isempty(results.roc.pd)
        figure('Name', 'ROC Curves', 'Visible', 'off');
        hold on; grid on;
        for d = 1:nDet
            plot(results.roc.pfaActual(d,:), results.roc.pd(d,:), ...
                'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
                'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
        end
        % Random detector reference line
        plot([0 1], [0 1], 'k:', 'LineWidth', 1.5, 'DisplayName', 'Random');
        xlabel('Measured False-Alarm Probability, P_{FA}');
        ylabel('Detection Probability, P_D');
        title(sprintf('ROC Curves at %g dB SNR (%s)', ...
            results.roc.snrDb, results.config.signal.modulation));
        xlim([0 1]); ylim([0 1.05]);
        legend('Location', 'bestoutside');
        print(fullfile(figDir, 'fig_roc.png'), '-dpng', '-r150');
        close;
    end

    % ==================================================================
    % Figure 5: Detection CI error bars at 0 dB
    % ==================================================================
    pdLower = results.detectionCI95.lower(:, snrIdx0)';
    pdUpper = results.detectionCI95.upper(:, snrIdx0)';
    figure('Name', 'Pd CI at 0 dB', 'Visible', 'off');
    hold on; grid on;
    x = 1:nDet;
    bars = bar(pd0);
    set(bars, 'FaceColor', [0.2 0.6 0.4], 'EdgeColor', [0 0 0]);
    % Manual error bars: draw vertical lines with caps
    for k = 1:nDet
        lo = max(0, pdLower(k));
        hi = min(1, pdUpper(k));
        if hi > lo
            line([x(k) x(k)], [lo hi], 'Color', [0 0 0], 'LineWidth', 1.5);
            cap = 0.08;
            line([x(k)-cap x(k)+cap], [lo lo], 'Color', [0 0 0], 'LineWidth', 1.5);
            line([x(k)-cap x(k)+cap], [hi hi], 'Color', [0 0 0], 'LineWidth', 1.5);
        end
    end
    plot(x, pd0, 'ko', 'MarkerSize', 6, 'MarkerFaceColor', [1 1 1], ...
        'DisplayName', 'P_D');
    set(gca, 'XTick', x, 'XTickLabel', results.detectorNames);
    xlabel('Detector');
    ylabel('Detection Probability, P_D (at 0 dB SNR)');
    title('P_D with 95% Wilson Confidence Intervals (0 dB SNR)');
    ylim([0 1.05]);
    print(fullfile(figDir, 'fig_pd_ci.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure 6: Threshold comparison
    % ==================================================================
    figure('Name', 'Thresholds', 'Visible', 'off');
    hold on; grid on;
    bars = bar(results.thresholds);
    set(bars, 'FaceColor', [0.8 0.4 0.2], 'EdgeColor', [0 0 0]);
    set(gca, 'XTick', 1:nDet, 'XTickLabel', results.detectorNames);
    xlabel('Detector');
    ylabel('Calibrated Threshold');
    title('Detector Thresholds at Target Pfa = 0.1');
    print(fullfile(figDir, 'fig_thresholds.png'), '-dpng', '-r150');
    close;

    fprintf('All figures saved to: %s/\n', figDir);
    fprintf('  fig_pd_vs_snr.png\n');
    fprintf('  fig_pfa_validation.png\n');
    fprintf('  fig_pd_comparison.png\n');
    fprintf('  fig_pd_ci.png\n');
    fprintf('  fig_thresholds.png\n');
    if isfield(results, 'roc') && isfield(results.roc, 'pd') && ...
            ~isempty(results.roc.pd)
        fprintf('  fig_roc.png\n');
    end
end
