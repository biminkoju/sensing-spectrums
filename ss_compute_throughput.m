function throughput = ss_compute_throughput(results, cfg)
%SS_COMPUTE_THROUGHPUT Compute sensing throughput and energy metrics.
%
%   throughput = ss_compute_throughput(results, cfg)
%
% Inputs:
%   results - result structure from run_spectrum_sensing
%   cfg     - config structure used for the experiment
%
% Outputs:
%   throughput - struct with fields:
%     .sensingTimePerSnr  - seconds spent sensing per SNR point
%     .bitsPerSecond      - effective throughput (bits/sec) per detector
%     .energyPerDetection - joules per detection per detector
%     .samplesPerDetection - average samples consumed per detection
%     .detectorEnergyMs   - detector computation energy proxy (ms)
%     .spectralEfficiency - bits/sec/Hz per detector

    if nargin < 2 || isempty(cfg)
        cfg = ss_default_config();
    end

    nDet = numel(results.detectorNames);
    nSnr = numel(results.snrDb);
    nSamples = cfg.signal.numSamples;
    sps = cfg.signal.samplesPerSymbol;
    sampleRate = 1e6; % Hz (default, matches ss_receive_signal)
    bitsPerSymbol = 2; % QPSK default

    % Determine bits per symbol from modulation
    modName = lower(cfg.signal.modulation);
    switch modName
        case 'bpsk', bitsPerSymbol = 1;
        case 'qpsk', bitsPerSymbol = 2;
        case '8psk', bitsPerSymbol = 3;
        case '16qam', bitsPerSymbol = 4;
        case '64qam', bitsPerSymbol = 6;
        otherwise, bitsPerSymbol = 2;
    end

    symbolRate = sampleRate / sps; % symbols/sec
    dataRate = symbolRate * bitsPerSymbol; % bits/sec (raw channel rate)

    % Sensing time per SNR point (seconds)
    % Each H1 trial consumes nSamples samples at sampleRate
    sensingTimePerTrial = nSamples / sampleRate;
    sensingTimePerSnr = results.experiment.trialCountPerSnr * sensingTimePerTrial;

    % Per-detector metrics
    throughput.sensingTimePerSnr = sensingTimePerSnr * ones(nDet, 1);
    throughput.bitsPerSecond = zeros(nDet, 1);
    throughput.energyPerDetection = zeros(nDet, 1);
    throughput.samplesPerDetection = zeros(nDet, 1);
    throughput.detectorEnergyMs = zeros(nDet, 1);
    throughput.spectralEfficiency = zeros(nDet, 1);

    % Energy model: assume 100 mW receiver power during sensing
    rxPowerW = 0.1; % Watts

    for d = 1:nDet
        % Effective throughput: Pd * dataRate (successful detections per sec)
        % Average Pd across all SNR points
        avgPd = mean(results.detectionProbability(d, :));
        throughput.bitsPerSecond(d) = avgPd * dataRate;

        % Energy per detection: sensing time * receiver power
        % Using SPRT average samples if available, else full nSamples
        if isfield(results, 'sprtAvgSamples') && ~isempty(results.sprtAvgSamples)
            avgSamples = results.sprtAvgSamples(d);
        else
            avgSamples = nSamples;
        end
        throughput.samplesPerDetection(d) = avgSamples;
        sensingTimePerDet = avgSamples / sampleRate;
        throughput.detectorEnergyMs(d) = sensingTimePerDet * rxPowerW * 1000; % mJ
        throughput.energyPerDetection(d) = sensingTimePerDet * rxPowerW; % Joules

        % Spectral efficiency: bits/sec/Hz = Pd * dataRate / sampleRate
        throughput.spectralEfficiency(d) = avgPd * dataRate / sampleRate;
    end

    % Summary across all detectors
    throughput.avgBitsPerSecond = mean(throughput.bitsPerSecond);
    throughput.avgEnergyPerDetection = mean(throughput.energyPerDetection);
    throughput.avgSpectralEfficiency = mean(throughput.spectralEfficiency);
    throughput.dataRate = dataRate;
    throughput.sampleRate = sampleRate;
    throughput.bitsPerSymbol = bitsPerSymbol;
    throughput.rxPowerW = rxPowerW;

    fprintf('\n=== Throughput & Energy Analysis ===\n');
    fprintf('Sample rate: %.0f Hz, Data rate: %.0f bps\n', sampleRate, dataRate);
    fprintf('Sensing time per SNR point: %.3f s (%d trials x %.6f s)\n', ...
        sensingTimePerSnr, results.experiment.trialCountPerSnr, sensingTimePerTrial);
    fprintf('%-12s %-14s %-16s %-16s %-14s\n', ...
        'Detector', 'Bits/sec', 'Energy/det (uJ)', 'Samples/det', 'Spec Eff (b/s/Hz)');
    for d = 1:nDet
        fprintf('%-12s %-14.1f %-16.1f %-16.1f %-14.3f\n', ...
            results.detectorNames{d}, ...
            throughput.bitsPerSecond(d), ...
            throughput.energyPerDetection(d) * 1e6, ...
            throughput.samplesPerDetection(d), ...
            throughput.spectralEfficiency(d));
    end
end
