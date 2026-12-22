function ss_generate_full_range_figures()
%SS_GENERATE_FULL_RANGE_FIGURES Generate comparison charts across full SNR range.
% Loads results/spectrum_sensing_results.mat and produces full-range figures.

    addpath(genpath(pwd));

    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    load(fullfile(figDir, 'spectrum_sensing_results.mat'));

    nDet = numel(results.detectorNames);
    nSnr = numel(results.snrDb);
    colors = lines(nDet);
    markers = {'o','s','^','v','d','p','*','x','+','.'};

    % ==================================================================
    % Figure: Pd vs SNR for all detectors with CI shading
    % ==================================================================
    figure('Name', 'Pd vs SNR Full Range', 'Visible', 'off');
    hold on; grid on;
    for d = 1:nDet
        pd = results.detectionProbability(d, :);
        pdLower = results.detectionCI95.lower(d, :)';
        pdUpper = results.detectionCI95.upper(d, :)';
        plot(results.snrDb, pd, ...
            'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
            'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
        % CI shading
        if any(pdUpper > pdLower)
            area([results.snrDb fliplr(results.snrDb)], ...
                [pdUpper fliplr(pdLower)], ...
                'FaceColor', colors(d,:), 'FaceAlpha', 0.15, 'EdgeColor', 'none');
        end
    end
    xlabel('SNR (dB)');
    ylabel('Detection Probability, P_D');
    title(sprintf('P_D vs SNR - Full Range (%s, %d antennas, %d samples)', ...
        results.config.signal.modulation, ...
        results.config.receiver.numAntennas, ...
        results.config.signal.numSamples));
    xlim([results.snrDb(1) results.snrDb(end)]);
    ylim([0 1.05]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pd_vs_snr_fullrange.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure: Pfa validation vs SNR (should be flat ~target)
    % ==================================================================
    figure('Name', 'Pfa vs SNR', 'Visible', 'off');
    hold on; grid on;
    pfaMat = zeros(nDet, nSnr);
    for d = 1:nDet
        % Pfa is scalar per detector (validation), plot as constant line
        pfaMat(d, :) = results.falseAlarmProbability(d) * ones(1, nSnr);
    end
    for d = 1:nDet
        plot(results.snrDb, pfaMat(d, :), ...
            'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
            'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
    end
    hold on;
    plot([results.snrDb(1) results.snrDb(end)], ...
        [results.targetPfa results.targetPfa], ...
        'r--', 'LineWidth', 2, 'DisplayName', 'Target Pfa');
    xlabel('SNR (dB)');
    ylabel('Measured False-Alarm Probability, P_{FA}');
    title(sprintf('Validated P_{FA} vs SNR (target = %.3g)', results.targetPfa));
    xlim([results.snrDb(1) results.snrDb(end)]);
    ylim([0 max(0.5, max(results.falseAlarmProbability)*1.4)]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pfa_vs_snr.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure: Pd at each SNR as grouped bar chart
    % ==================================================================
    figure('Name', 'Pd by SNR Grouped', 'Visible', 'off');
    hold on; grid on;
    barWidth = 0.08;
    x = 1:nSnr;
    for d = 1:nDet
        pd = results.detectionProbability(d, :);
        bar(x + (d - (nDet+1)/2) * barWidth, pd, barWidth, ...
            'FaceColor', colors(d,:), 'EdgeColor', [0 0 0], ...
            'DisplayName', results.detectorNames{d});
        hold on;
    end
    set(gca, 'XTick', x, 'XTickLabel', results.snrDb);
    xlabel('SNR (dB)');
    ylabel('Detection Probability, P_D');
    title('P_D vs SNR - Grouped Bar Chart by Detector');
    ylim([0 1.05]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pd_vs_snr_grouped.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure: Pd vs SNR with CI error bars at each point
    % ==================================================================
    figure('Name', 'Pd vs SNR with CI', 'Visible', 'off');
    hold on; grid on;
    for d = 1:nDet
        pd = results.detectionProbability(d, :);
        pdLower = results.detectionCI95.lower(d, :)';
        pdUpper = results.detectionCI95.upper(d, :)';
        loErr = pd - pdLower;
        hiErr = pdUpper - pd;
        % Octave errorbar doesn't support Name-Value, so draw manually
        plot(results.snrDb, pd, ...
            'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
            'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
        for k = 1:nSnr
            lo = max(0, pdLower(k));
            hi = min(1, pdUpper(k));
            if hi > lo
                line([results.snrDb(k) results.snrDb(k)], [lo hi], ...
                    'Color', colors(d,:), 'LineWidth', 1);
                cap = 0.15;
                line([results.snrDb(k)-cap results.snrDb(k)+cap], [lo lo], ...
                    'Color', colors(d,:), 'LineWidth', 1);
                line([results.snrDb(k)-cap results.snrDb(k)+cap], [hi hi], ...
                    'Color', colors(d,:), 'LineWidth', 1);
            end
        end
    end
    xlabel('SNR (dB)');
    ylabel('Detection Probability, P_D');
    title('P_D vs SNR with 95% Wilson Confidence Intervals');
    xlim([results.snrDb(1) results.snrDb(end)]);
    ylim([0 1.05]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_pd_vs_snr_ci.png'), '-dpng', '-r150');
    close;

    % ==================================================================
    % Figure: Detection count vs SNR (raw counts)
    % ==================================================================
    figure('Name', 'Detection Count vs SNR', 'Visible', 'off');
    hold on; grid on;
    for d = 1:nDet
        plot(results.snrDb, results.detectionCount(d, :), ...
            'LineWidth', 2, 'MarkerSize', 6, 'Marker', markers{d}, ...
            'Color', colors(d,:), 'DisplayName', results.detectorNames{d});
    end
    xlabel('SNR (dB)');
    ylabel(['Detection Count (out of ' num2str(results.experiment.trialCountPerSnr) ' trials)']);
    title('Detection Count vs SNR');
    xlim([results.snrDb(1) results.snrDb(end)]);
    ylim([0 results.experiment.trialCountPerSnr * 1.05]);
    legend('Location', 'bestoutside');
    print(fullfile(figDir, 'fig_detection_count_vs_snr.png'), '-dpng', '-r150');
    close;

    fprintf('Full-range figures saved to: %s/\n', figDir);
    fprintf('  fig_pd_vs_snr_fullrange.png\n');
    fprintf('  fig_pfa_vs_snr.png\n');
    fprintf('  fig_pd_vs_snr_grouped.png\n');
    fprintf('  fig_pd_vs_snr_ci.png\n');
    fprintf('  fig_detection_count_vs_snr.png\n');
end
