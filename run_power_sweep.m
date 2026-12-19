function sweep = run_power_sweep(powerScales, userConfig)
%RUN_POWER_SWEEP Compare detectors at multiple linear transmit-power scales.
%
% Example:
%   powers = [0.1 0.25 0.5 1 2 4];
%   sweep = run_power_sweep(powers, struct());
%
% powerScale multiplies signal power. Its SNR offset is 10*log10(powerScale).
% Each run uses a separate H1 seed and shared H0 calibration data.

    if nargin < 2 || isempty(userConfig)
        userConfig = struct();
    end
    if ~isvector(powerScales) || isempty(powerScales) || ...
            any(isnan(powerScales(:)) | isinf(powerScales(:))) || any(powerScales <= 0)
        error('powerScales must be a non-empty vector of finite positive values.');
    end

    baseCfg = ss_default_config(userConfig);
    baseCfg = ss_validate_config(baseCfg);
    powerScales = powerScales(:).';

    sweep.powerScales = powerScales;
    sweep.results = cell(1, numel(powerScales));
    for k = 1:numel(powerScales)
        cfg = baseCfg;
        cfg.signal.powerScale = powerScales(k);
        cfg.simulation.experimentSeed = mod(baseCfg.simulation.experimentSeed + k - 1, 4294967296);
        cfg.output.plot = false;
        cfg.output.saveMat = false;
        if baseCfg.simulation.verbose
            fprintf('\n=== Signal power scale %g (%+.2f dB) ===\n', ...
                powerScales(k), 10 * log10(powerScales(k)));
        end
        sweep.results{k} = run_spectrum_sensing(cfg);
    end

    sweep.detectorNames = baseCfg.detectors;
    sweep.snrDb = baseCfg.sensing.snrDb;
    sweep.config = baseCfg;

    if baseCfg.output.plot
        for d = 1:numel(baseCfg.detectors)
            figure('Name', ['Power comparison: ' baseCfg.detectors{d}]);
            hold on;
            labels = cell(1, numel(powerScales));
            for k = 1:numel(powerScales)
                result = sweep.results{k};
                plot(result.snrDb, result.detectionProbability(d, :), '-o', ...
                    'LineWidth', 1.4, 'MarkerSize', 4);
                labels{k} = sprintf('scale %.3g (%+.1f dB)', ...
                    powerScales(k), 10 * log10(powerScales(k)));
            end
            grid on;
            xlabel('Nominal SNR (dB)');
            ylabel('Detection probability, P_D');
            title(['Signal-power comparison using ' baseCfg.detectors{d}]);
            legend(labels, 'Location', 'southeast');
            ylim([0 1]);
            hold off;
        end
    end

    if baseCfg.output.saveMat
        outDir = fileparts(baseCfg.output.fileName);
        if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
            mkdir(outDir);
        end
        save(baseCfg.output.fileName, 'sweep');
        fprintf('Saved power-sweep results to: %s\n', baseCfg.output.fileName);
    end
end
