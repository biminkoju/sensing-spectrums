function results = ss_run_full_sweep()
%SS_RUN_FULL_SWEEP Comprehensive detector sweep across SNR and modulation.
%
% Tests all 10 detectors at multiple SNR points using BPSK, QPSK, 16QAM,
% and 64QAM modulations. Produces Pd vs SNR curves and saves CSV + figures.
%
%   results = ss_run_full_sweep()

    % Ensure output directory
    figDir = 'results';
    if ~exist(figDir, 'dir')
        mkdir(figDir);
    end

    snrDb = -20:2:10;           % Wide SNR range to see detector curves
    modulations = {'BPSK', 'QPSK', '16QAM', '64QAM'};
    detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
                 'cav', 'os_cfar', 'me', 'glrt_unknown'};

    nSnr = numel(snrDb);
    nMod = numel(modulations);
    nDet = numel(detectors);

    results = struct();
    results.snrDb = snrDb;
    results.modulations = modulations;
    results.detectorNames = detectors;
    results.Pd = zeros(nDet, nMod, nSnr);
    results.Pfa = zeros(nDet, nMod);

    fprintf('=== Full Detector Sweep: SNR x Modulation ===\n');
    fprintf('SNR range: %d to %d dB (%d points)\n', snrDb(1), snrDb(end), nSnr);
    fprintf('Modulations: %s\n\n', strjoin(modulations, ', '));

    for m = 1:nMod
        modName = modulations{m};
        fprintf('--- Modulation: %s ---\n', modName);

        for d = 1:nDet
            detName = detectors{d};

            cfg = struct();
            cfg.signal.modulation = modName;
            cfg.signal.numSamples = 256;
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
            cfg.simulation.calibrationSeed = 100000 + m * 1000 + d;
            cfg.simulation.validationSeed = 200000 + m * 1000 + d;
            cfg.simulation.experimentSeed = 300000 + m * 1000 + d;
            cfg.simulation.numTrials = 1000;
            cfg.simulation.calibrationTrials = 2000;
            cfg.simulation.validationTrials = 2000;
            cfg.simulation.verbose = false;
            cfg.simulation.parallel = false;
            cfg.detectors = {detName};  % One detector at a time
            cfg.roc.enabled = false;
            cfg.output.plot = false;
            cfg.output.saveMat = false;

            expResults = run_spectrum_sensing(cfg);

            results.Pd(d, m, :) = expResults.detectionProbability(1, :);
            results.Pfa(d, m) = expResults.falseAlarmProbability(1);
        end
        fprintf('\n');
    end

    % Print summary table: Pd at each SNR for each modulation
    for m = 1:nMod
        modName = modulations{m};
        fprintf('=== Pd at each SNR for %s ===\n', modName);
        fprintf('%-12s', 'Detector');
        for s = 1:nSnr
            fprintf(' %5d dB', snrDb(s));
        end
        fprintf('\n');
        fprintf('%-12s', '--------');
        for s = 1:nSnr
            fprintf(' %5s', '-----');
        end
        fprintf('\n');
        for d = 1:nDet
            fprintf('%-12s', detectors{d});
            for s = 1:nSnr
                fprintf(' %5.2f', results.Pd(d, m, s));
            end
            fprintf('\n');
        end
        fprintf('\n');
    end

    % Save CSV
    csvFile = 'results/full_sweep_results.csv';
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,Modulation,SNRdB,Pd,Pfa\n');
    for m = 1:nMod
        for d = 1:nDet
            for s = 1:nSnr
                fprintf(fid, '%s,%s,%d,%.4f,%.4f\n', ...
                    detectors{d}, modulations{m}, snrDb(s), ...
                    results.Pd(d, m, s), results.Pfa(d, m));
            end
        end
    end
    fclose(fid);
    fprintf('Saved CSV to: %s\n', csvFile);

    % Generate Pd vs SNR figure
    figure('visible', 'off');
    colors = lines(nDet);
    markers = {'o', 's', '^', 'v', 'd', 'p', '*', 'x', '+', '.'};
    hold on;
    for d = 1:nDet
        m = markers{mod(d-1, numel(markers)) + 1};
        plot(snrDb, squeeze(results.Pd(d, 1, :)), ...
            'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', m, ...
            'Color', colors(d, :), 'DisplayName', detectors{d});
    end
    xlabel('SNR (dB)');
    ylabel('Probability of Detection (Pd)');
    title('Pd vs SNR - QPSK, 4 antennas, 256 samples');
    ylim([0, 1.05]);
    grid on;
    legend('location', 'bestoutside');
    print([figDir, '/fig_full_sweep_qpsk.png'], '-dpng', '-r150');
    close;
    fprintf('Saved figure: %s/fig_full_sweep_qpsk.png\n', figDir);

    fprintf('\nFull sweep complete.\n');

end