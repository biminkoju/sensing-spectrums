function ss_paper_figures()
%SS_PAPER_FIGURES Generate publication-quality figures from sweep results.
%
% Runs all three sweep scripts (noise uncertainty, channel mismatch,
% sample size) and saves figures as PNG files for use in papers.
%
% Figures saved:
%   results/fig_noise_uncertainty.png   - Pd vs noise uncertainty (ED vs MME)
%   results/fig_channel_mismatch.png    - Pd vs channel model
%   results/fig_sample_size.png         - Pd vs numSamples

    % Ensure output directory exists
    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    % ================================================================
    % Figure 1: Noise uncertainty sweep - Pd vs uncertainty at 0 dB SNR
    % ================================================================
    fprintf('Generating Figure 1: Noise uncertainty sweep...\n');
    uncVec = [0, 0.5, 1, 2];
    snrDb = [-10, 0];
    detectors = {'ed', 'mme', 'me', 'glrt_unknown'};  % key detectors
    nUnc = numel(uncVec);

    PdEd = zeros(1, nUnc);
    PdMME = zeros(1, nUnc);

    for u = 1:nUnc
        cfg = struct();
        cfg.signal.modulation = 'QPSK';
        cfg.signal.numSamples = 256;
        cfg.signal.samplesPerSymbol = 4;
        cfg.signal.powerScale = 1;
        cfg.signal.customGenerator = [];
        cfg.receiver.numAntennas = 4;
        cfg.receiver.noiseCorrelation = eye(4);
        cfg.noise.variance = 1;
        cfg.noise.uncertaintyDb = uncVec(u);
        cfg.channel.model = 'awgn';
        cfg.channel.spatialCorrelation = eye(4);
        cfg.sensing.snrDb = snrDb;
        cfg.sensing.targetPfa = 0.1;
        cfg.simulation.seed = 20261220;
        cfg.simulation.calibrationSeed = 100000 + u;
        cfg.simulation.validationSeed = 200000 + u;
        cfg.simulation.experimentSeed = 300000 + u;
        cfg.simulation.numTrials = 1000;
        cfg.simulation.calibrationTrials = 2000;
        cfg.simulation.validationTrials = 2000;
        cfg.simulation.verbose = false;
        cfg.simulation.parallel = false;
        cfg.detectors = detectors;
        cfg.roc.enabled = false;
        cfg.output.plot = false;
        cfg.output.saveMat = false;

        expResults = run_spectrum_sensing(cfg);
        snrIdx = find(snrDb == 0);
        % Detector order from cfg.detectors: ed=1, mme=2
        PdEd(u) = expResults.detectionProbability(1, snrIdx);
        PdMME(u) = expResults.detectionProbability(2, snrIdx);
    end

    figure('visible', 'off');
    plot(uncVec, PdEd, '-o', 'LineWidth', 2, 'MarkerSize', 6, 'DisplayName', 'Energy Detector');
    hold on;
    plot(uncVec, PdMME, '-s', 'LineWidth', 2, 'MarkerSize', 6, 'DisplayName', 'MME');
    xlabel('Noise Uncertainty (dB)');
    ylabel('Probability of Detection (Pd)');
    title('Pd at 0 dB SNR vs Noise Uncertainty');
    ylim([0, 1.05]);
    grid on;
    legend('location', 'best');
    print([figDir, '/fig_noise_uncertainty.png'], '-dpng', '-r150');
    close;
    fprintf('  Saved: %s/fig_noise_uncertainty.png\n', figDir);

    % ================================================================
    % Figure 2: Channel mismatch - Pd vs channel model at 0 dB SNR
    % ================================================================
    fprintf('Generating Figure 2: Channel mismatch sweep...\n');
    channelModels = {'awgn', 'rayleigh', 'rician'};
    nCh = numel(channelModels);

    PdAll = zeros(numel(detectors), nCh);

    for c = 1:nCh
        ch = channelModels{c};
        cfg = struct();
        cfg.signal.modulation = 'QPSK';
        cfg.signal.numSamples = 256;
        cfg.signal.samplesPerSymbol = 4;
        cfg.signal.powerScale = 1;
        cfg.signal.customGenerator = [];
        cfg.receiver.numAntennas = 4;
        cfg.receiver.noiseCorrelation = eye(4);
        cfg.noise.variance = 1;
        cfg.noise.uncertaintyDb = 0;
        cfg.channel.model = ch;
        cfg.channel.ricianK = 5;
        cfg.channel.spatialCorrelation = eye(4);
        cfg.sensing.snrDb = snrDb;
        cfg.sensing.targetPfa = 0.1;
        cfg.simulation.seed = 20261220;
        cfg.simulation.calibrationSeed = 400000 + c;
        cfg.simulation.validationSeed = 500000 + c;
        cfg.simulation.experimentSeed = 600000 + c;
        cfg.simulation.numTrials = 1000;
        cfg.simulation.calibrationTrials = 2000;
        cfg.simulation.validationTrials = 2000;
        cfg.simulation.verbose = false;
        cfg.simulation.parallel = false;
        cfg.detectors = detectors;
        cfg.roc.enabled = false;
        cfg.output.plot = false;
        cfg.output.saveMat = false;

        expResults = run_spectrum_sensing(cfg);
        snrIdx = find(snrDb == 0);
        PdAll(:, c) = expResults.detectionProbability(:, snrIdx);
    end

    figure('visible', 'off');
    markers = {'o', 's', '^', 'v', 'd', 'p', '*', 'x', '+', '.'};
    colors = lines(numel(detectors));
    x = 1:nCh;
    hold on;
    for d = 1:numel(detectors)
        m = markers{mod(d-1, numel(markers)) + 1};
        plot(x, PdAll(d, :), 'LineWidth', 2, 'MarkerSize', 6, 'Marker', m, ...
            'Color', colors(d, :), 'DisplayName', detectors{d});
    end
    set(gca, 'XTick', x, 'XTickLabel', channelModels);
    xlabel('Channel Model');
    ylabel('Probability of Detection (Pd)');
    title('Pd at 0 dB SNR vs Channel Model');
    ylim([0, 1.05]);
    grid on;
    legend();
    print([figDir, '/fig_channel_mismatch.png'], '-dpng', '-r150');
    close;
    fprintf('  Saved: %s/fig_channel_mismatch.png\n', figDir);

    % ================================================================
    % Figure 3: Sample size sweep - Pd vs numSamples at 0 dB SNR
    % ================================================================
    fprintf('Generating Figure 3: Sample size sweep...\n');
    numSamplesVec = [64, 128, 256, 512];
    nN = numel(numSamplesVec);

    PdAll2 = zeros(numel(detectors), nN);

    for n = 1:nN
        nSamples = numSamplesVec(n);
        cfg = struct();
        cfg.signal.modulation = 'QPSK';
        cfg.signal.numSamples = nSamples;
        cfg.signal.samplesPerSymbol = 4;
        cfg.signal.powerScale = 1;
        cfg.signal.customGenerator = [];
        cfg.receiver.numAntennas = 4;
        cfg.receiver.noiseCorrelation = eye(4);
        cfg.noise.variance = 1;
        cfg.noise.uncertaintyDb = 0;
        cfg.channel.model = 'awgn';
        cfg.channel.spatialCorrelation = eye(4);
        cfg.sensing.snrDb = snrDb;
        cfg.sensing.targetPfa = 0.1;
        cfg.simulation.seed = 20261220;
        cfg.simulation.calibrationSeed = 700000 + n;
        cfg.simulation.validationSeed = 800000 + n;
        cfg.simulation.experimentSeed = 900000 + n;
        cfg.simulation.numTrials = 1000;
        cfg.simulation.calibrationTrials = 2000;
        cfg.simulation.validationTrials = 2000;
        cfg.simulation.verbose = false;
        cfg.simulation.parallel = false;
        cfg.detectors = detectors;
        cfg.roc.enabled = false;
        cfg.output.plot = false;
        cfg.output.saveMat = false;

        expResults = run_spectrum_sensing(cfg);
        snrIdx = find(snrDb == 0);
        PdAll2(:, n) = expResults.detectionProbability(:, snrIdx);
    end

    figure('visible', 'off');
    markers = {'o', 's', '^', 'v', 'd', 'p', '*', 'x', '+', '.'};
    colors = lines(numel(detectors));
    hold on;
    for d = 1:numel(detectors)
        m = markers{mod(d-1, numel(markers)) + 1};
        plot(numSamplesVec, PdAll2(d, :), 'LineWidth', 2, 'MarkerSize', 6, 'Marker', m, ...
            'Color', colors(d, :), 'DisplayName', detectors{d});
    end
    xlabel('Number of Samples');
    ylabel('Probability of Detection (Pd)');
    title('Pd at 0 dB SNR vs Observation Length');
    ylim([0, 1.05]);
    grid on;
    legend();
    print([figDir, '/fig_sample_size.png'], '-dpng', '-r150');
    close;
    fprintf('  Saved: %s/fig_sample_size.png\n', figDir);

    fprintf('\nAll figures saved to: %s/\n', figDir);

end