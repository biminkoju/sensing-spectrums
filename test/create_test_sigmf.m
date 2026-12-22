function create_test_sigmf()
%CREATE_TEST_SIGMF Create synthetic SigMF test files for real data testing.
%
% Creates two SigMF recordings:
%   test_signal_present.sigmf-meta / .sigmf-data  - QPSK signal + AWGN at 0 dB
%   test_noise_only.sigmf-meta / .sigmf-data        - AWGN only
%
% These are used to validate the real data pipeline end-to-end.

    rng(20261220);
    nSamples = 100000; % 100k samples
    sampleRate = 1e6;

    % --- Generate QPSK signal at 0 dB SNR ---
    nSym = 25000;
    syms = randi([0 3], nSym, 1);
    qpsk = exp(1j * pi/4 * (2*syms - 1)); % QPSK constellation
    sps = 4;
    signal = kron(qpsk, ones(sps, 1)); % upsample
    signal = signal(1:nSamples); % truncate to nSamples
    signal = signal / sqrt(mean(abs(signal).^2)); % normalize power

    % AWGN at 0 dB SNR
    noise = (randn(nSamples, 1) + 1j*randn(nSamples, 1)) / sqrt(2);
    dataPresent = signal + noise; % 0 dB SNR

    % --- Generate noise only ---
    dataAbsent = (randn(nSamples, 1) + 1j*randn(nSamples, 1)) / sqrt(2);

    % --- Write SigMF files ---
    testDir = '/home/bimin/Documents/project/spectrum-sensing/test/unit/test_sigmf';
    if ~exist(testDir, 'dir')
        mkdir(testDir);
    end

    % Helper: write complex64 interleaved
    function writeSigMF(dataFile, metaFile, dataVec, sr, snrDb)
        fid = fopen(dataFile, 'w');
        % Interleave real/imag as float32: [r0, i0, r1, i1, ...]
        interleaved = zeros(2 * numel(dataVec), 1, 'single');
        interleaved(1:2:end) = single(real(dataVec(:)));
        interleaved(2:2:end) = single(imag(dataVec(:)));
        fwrite(fid, interleaved, 'float32');
        fclose(fid);

        % Metadata JSON
        meta = struct();
        meta.core = struct();
        meta.core.datatype = 'cf32_le';
        meta.core.sample_rate = num2str(sr);
        meta.core.sample_start = '0';
        meta.core.version = '1.2.6';
        meta.core.author = 'spectrum-sensing test';
        meta.core.description = sprintf('Synthetic test: SNR=%.1f dB, %d samples', snrDb, numel(dataVec));
        meta.global = struct();
        meta.global.core = struct();
        meta.global.core.datatype = meta.core.datatype;
        meta.global.core.sample_rate = meta.core.sample_rate;
        meta.global.core.sample_start = meta.core.sample_start;
        meta.global.core.version = meta.core.version;
        meta.captures = struct();
        meta.captures.core = struct();
        meta.captures.core.sample_start = '0';
        meta.captures.core.frequency = num2str(2.4e9);
        meta.annotations = [];

        jsonStr = jsonencode(meta);
        fid = fopen(metaFile, 'w');
        fprintf(fid, '%s', jsonStr);
        fclose(fid);
    end

    writeSigMF(fullfile(testDir, 'test_signal_present.sigmf-data'),
               fullfile(testDir, 'test_signal_present.sigmf-meta'),
               dataPresent, sampleRate, 0);
    writeSigMF(fullfile(testDir, 'test_noise_only.sigmf-data'),
               fullfile(testDir, 'test_noise_only.sigmf-meta'),
               dataAbsent, sampleRate, -inf);

    fprintf('Created test SigMF files in %s/\n', testDir);
    fprintf('  test_signal_present.sigmf-meta/.sigmf-data (QPSK @ 0 dB SNR)\n');
    fprintf('  test_noise_only.sigmf-meta/.sigmf-data (AWGN only)\n');
end
