function ss_plot_results(results, cfg)
%SS_PLOT_RESULTS Plot Pd-vs-SNR, validated Pfa, and ROC curves.

    figure('Name', 'Spectrum sensing: detection probability');
    hold on;
    for d = 1:numel(results.detectorNames)
        plot(results.snrDb, results.detectionProbability(d, :), '-o', ...
            'LineWidth', 1.5, 'MarkerSize', 5);
    end
    grid on;
    xlabel('SNR (dB)');
    ylabel('Detection probability, P_D');
    title(sprintf('%s: P_D at target P_{FA} = %.3g', ...
        cfg.signal.modulation, cfg.sensing.targetPfa));
    legend(results.detectorNames, 'Location', 'southeast');
    ylim([0 1]);
    hold off;

    figure('Name', 'Spectrum sensing: false-alarm validation');
    bar(results.falseAlarmProbability);
    hold on;
    plot([0.5 numel(results.detectorNames) + 0.5], ...
        [results.targetPfa results.targetPfa], 'k--', 'LineWidth', 1.2);
    set(gca, 'XTick', 1:numel(results.detectorNames));
    set(gca, 'XTickLabel', results.detectorNames);
    xlim([0.5 numel(results.detectorNames) + 0.5]);
    grid on;
    xlabel('Detector');
    ylabel('Measured false-alarm probability, P_{FA}');
    title('Independent noise-only P_{FA} validation');
    hold off;

    if cfg.roc.enabled && isfield(results.roc, 'pd')
        figure('Name', 'Spectrum sensing: ROC');
        hold on;
        for d = 1:numel(results.detectorNames)
            plot(results.roc.pfaActual(d, :), results.roc.pd(d, :), '-o', ...
                'LineWidth', 1.5, 'MarkerSize', 4);
        end
        grid on;
        xlabel('Measured false-alarm probability, P_{FA}');
        ylabel('Detection probability, P_D');
        title(sprintf('ROC at %g dB (%s)', results.roc.snrDb, cfg.signal.modulation));
        legend(results.detectorNames, 'Location', 'southeast');
        xlim([0 1]);
        ylim([0 1]);
        hold off;
    end
end
