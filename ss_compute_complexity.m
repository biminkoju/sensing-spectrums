function complexity = ss_compute_complexity(nSamplesVec, nRxVec, nTrialsBench)
%SS_COMPUTE_COMPLEXITY Computational complexity analysis per detector.
%
% Estimates floating-point operations per detection for each detector
% as a function of number of samples (N) and number of antennas (M).
% Complexity is reported as the leading-order term.
% Also measures wall-clock runtime per detection.
%
%   complexity = ss_compute_complexity()
%   complexity = ss_compute_complexity([256, 512, 1024], [1, 2, 4, 8])
%   complexity = ss_compute_complexity([256], [4], 500)  % 500 trials for timing

if nargin < 1 || isempty(nSamplesVec)
    nSamplesVec = [64, 128, 256, 512, 1024];
end
if nargin < 2 || isempty(nRxVec)
    nRxVec = [1, 2, 4, 8];
end
if nargin < 3 || isempty(nTrialsBench)
    nTrialsBench = 200;
end

detectors = {'ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment', ...
             'cav', 'os_cfar', 'me', 'glrt_unknown'};

nN = numel(nSamplesVec);
nM = numel(nRxVec);
nDet = numel(detectors);

complexity = struct();
complexity.detectorNames = detectors;
complexity.nSamplesVec = nSamplesVec;
complexity.nRxVec = nRxVec;
complexity.flops = zeros(nDet, nN, nM);  % estimated FLOPs per detection

fprintf('=== Computational Complexity Analysis ===\n');
fprintf('Leading-order FLOPs per detection (N=samples, M=antennas):\n\n');

% Theoretical complexity per detector:
%   ed:          O(N*M)           - sum of |x|^2 over N samples, M antennas
%   mme:         O(N*M^2 + M^3)   - covariance N*M^2 + eigendecomp M^3
%   ca_cfar:     O(N*M)           - energy per antenna + ordering
%   glrt:        O(N*M + M^2)     - matched filter + projection
%   cyclo:       O(N*M^2)         - cyclic correlation matrix
%   moment:      O(N*M)           - 2nd and 4th moments over N*M
%   cav:         O(N*M^2 + M^2)   - covariance + off-diagonal sum
%   os_cfar:     O(N*M + M log M) - energy + sort reference cells
%   me:          O(N*M^2 + M^3)   - covariance + max eigenvalue
%   glrt_unknown:O(N*M^2 + M^3)   - covariance + all eigenvalues

complexityNames = {'O(N*M)', 'O(N*M^2 + M^3)', 'O(N*M)', 'O(N*M + M^2)', ...
    'O(N*M^2)', 'O(N*M)', 'O(N*M^2 + M^2)', 'O(N*M + M log M)', ...
    'O(N*M^2 + M^3)', 'O(N*M^2 + M^3)'};

for d = 1:nDet
    fprintf('  %-12s %s\n', detectors{d}, complexityNames{d});
end

fprintf('\nEstimated FLOPs per detection (approximate constants):\n');
fprintf('%-12s', 'Detector');
for m = 1:nM
    for n = 1:nN
        fprintf(' M=%d,N=%d', nRxVec(m), nSamplesVec(n));
    end
end
fprintf('\n');

for d = 1:nDet
    fprintf('%-12s', detectors{d});
    for m = 1:nM
        for n = 1:nN
            N = nSamplesVec(n);
            M = nRxVec(m);
            flops = estimate_flops(detectors{d}, N, M);
            complexity.flops(d, n, m) = flops;
            fprintf(' %8.0f', flops);
        end
    end
    fprintf('\n');
end

% Save CSV
csvFile = 'results/detector_complexity.csv';
outDir = fileparts(csvFile);
if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
    mkdir(outDir);
end
fid = fopen(csvFile, 'w');
fprintf(fid, 'Detector,Complexity,NumSamples,NumAntennas,EstimatedFLOPs\n');
for d = 1:nDet
    for n = 1:nN
        for m = 1:nM
            fprintf(fid, '%s,%s,%d,%d,%.0f\n', ...
                detectors{d}, complexityNames{d}, ...
                nSamplesVec(n), nRxVec(m), complexity.flops(d, n, m));
        end
    end
end
fclose(fid);
fprintf('\nSaved results to: %s\n', csvFile);

    % ==================================================================
    % Measured wall-clock runtime benchmark (per detection, averaged)
    % ==================================================================
    fprintf('\n=== Measured Runtime per Detection (ms) ===\n');
    fprintf('Averaged over %d trials at N=256, M=4, SNR=0 dB.\n', nTrialsBench);
    benchSnr = 0;
    benchN = 256;
    benchM = 4;

    complexity.runtimeMs = zeros(nDet, 1);
    for d = 1:nDet
        cfgBench = ss_default_config();
        cfgBench.signal.modulation = 'QPSK';
        cfgBench.signal.numSamples = benchN;
        cfgBench.signal.samplesPerSymbol = 4;
        cfgBench.signal.powerScale = 1;
        cfgBench.signal.customGenerator = [];
        cfgBench.receiver.numAntennas = benchM;
        cfgBench.receiver.noiseCorrelation = eye(benchM);
        cfgBench.noise.variance = 1;
        cfgBench.noise.uncertaintyDb = 0;
        cfgBench.channel.model = 'awgn';
        cfgBench.channel.spatialCorrelation = eye(benchM);
        cfgBench.sensing.snrDb = benchSnr;
        cfgBench.sensing.targetPfa = 0.1;
        cfgBench.simulation.seed = 999;
        cfgBench.simulation.numTrials = nTrialsBench;
        cfgBench.simulation.calibrationTrials = 100;
        cfgBench.simulation.validationTrials = 100;
        cfgBench.simulation.verbose = false;
        cfgBench.simulation.parallel = false;
        cfgBench.detectors = {detectors{d}};
        cfgBench.roc.enabled = false;
        cfgBench.output.plot = false;
        cfgBench.output.saveMat = false;

        % Single full experiment to calibrate + measure detector timing
        resBench = ss_run_experiment(cfgBench);
        complexity.runtimeMs(d) = resBench.detectorTimeMs(d) / nTrialsBench;
        fprintf('  %-12s %.3f ms/detection\n', detectors{d}, ...
            complexity.runtimeMs(d));
    end

    % Save runtime to CSV
    csvFile = 'results/detector_runtime.csv';
    outDir = fileparts(csvFile);
    if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
        mkdir(outDir);
    end
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'Detector,EstimatedFLOPs_N256_M4,MeasuredRuntimeMs\n');
    nIdx = find(nSamplesVec == 256);
    mIdx = find(nRxVec == 4);
    for d = 1:nDet
        flopsAt = 0;
        if ~isempty(nIdx) && ~isempty(mIdx)
            flopsAt = complexity.flops(d, nIdx, mIdx);
        end
        fprintf(fid, '%s,%.0f,%.6f\n', detectors{d}, flopsAt, complexity.runtimeMs(d));
    end
    fclose(fid);
    fprintf('Saved runtime results to: %s\n', csvFile);

    % Print relative complexity ranking at N=256, M=4
    nIdx = find(nSamplesVec == 256);
    mIdx = find(nRxVec == 4);
    if ~isempty(nIdx) && ~isempty(mIdx)
        [~, rankIdx] = sort(squeeze(complexity.flops(:, nIdx, mIdx)), 'ascend');
        fprintf('\nRelative complexity ranking (N=256, M=4, lowest to highest):\n');
        for r = 1:nDet
            d = rankIdx(r);
            fprintf('  %d. %-12s %.0f FLOPs (%.3f ms)\n', r, detectors{d}, ...
                complexity.flops(d, nIdx, mIdx), complexity.runtimeMs(d));
        end
    end
end

function flops = estimate_flops(detName, N, M)
    switch detName
        case 'ed'
            flops = 5 * N * M;           % |x|^2 + sum per sample per antenna
        case 'mme'
            flops = 4 * N * M^2 + 10 * M^3;  % covariance + eigendecomp
        case 'ca_cfar'
            flops = 6 * N * M + 2 * M * log2(M);  % energy + sort
        case 'glrt'
            flops = 4 * N * M + 2 * M^2;  % matched filter + projection
        case 'cyclo'
            flops = 8 * N * M^2;          % cyclic correlation matrix
        case 'moment'
            flops = 10 * N * M;           % 2nd and 4th moments
        case 'cav'
            flops = 4 * N * M^2 + 2 * M^2;  % covariance + off-diagonal sum
        case 'os_cfar'
            flops = 6 * N * M + 3 * M * log2(M);  % energy + ordered sort
        case 'me'
            flops = 4 * N * M^2 + 8 * M^3;  % covariance + max eigenvalue
        case 'glrt_unknown'
            flops = 4 * N * M^2 + 12 * M^3;  % covariance + all eigenvalues
        otherwise
            flops = 0;
    end
end