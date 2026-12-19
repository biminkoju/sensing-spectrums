% test_ss_validate_config.m - Unit tests for configuration validation

addpath(pwd);

%% Test 1: Valid minimal config passes
cfg = struct();
cfg.simulation.numTrials = 100;
cfg.simulation.calibrationTrials = 200;
cfg.simulation.validationTrials = 200;
cfg.signal.numSamples = 64;
cfg.signal.samplesPerSymbol = 4;
cfg.receiver.numAntennas = 2;
cfg.detectors = {'ed', 'mme'};
cfg.signal.powerScale = 1;
cfg.noise.variance = 1;
cfg.noise.uncertaintyDb = 0;
cfg.sensing.targetPfa = 0.1;
cfg.sensing.snrDb = [-10, 0];
cfg.signal.modulation = 'QPSK';
cfg.receiver.noiseCorrelation = [];
cfg.channel.spatialCorrelation = [];
cfg.channel.model = 'awgn';
cfg.channel.ricianK = 5;
cfg.roc.enabled = false;
cfg.simulation.seed = 12345;
cfg.simulation.calibrationSeed = [];
cfg.simulation.validationSeed = [];
cfg.simulation.experimentSeed = [];

cfg = ss_validate_config(cfg); % Should not throw

%% Test 2: Invalid numTrials (not positive integer)
cfg2 = cfg;
cfg2.simulation.numTrials = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative numTrials');
catch err
    assert(~isempty(strfind(err.message, 'positive integer')), 'Wrong error for numTrials');
end

cfg2.simulation.numTrials = 1.5;
try
    ss_validate_config(cfg2);
    error('Should fail for non-integer numTrials');
catch
end

%% Test 3: Invalid targetPfa
cfg2 = cfg;
cfg2.sensing.targetPfa = 0;
try
    ss_validate_config(cfg2);
    error('Should fail for Pfa=0');
catch
end

cfg2.sensing.targetPfa = 1;
try
    ss_validate_config(cfg2);
    error('Should fail for Pfa=1');
catch
end

cfg2.sensing.targetPfa = 1.5;
try
    ss_validate_config(cfg2);
    error('Should fail for Pfa>1');
catch
end

%% Test 4: Invalid SNR vector
cfg2 = cfg;
cfg2.sensing.snrDb = [];
try
    ss_validate_config(cfg2);
    error('Should fail for empty SNR');
catch
end

cfg2.sensing.snrDb = [1, NaN];
try
    ss_validate_config(cfg2);
    error('Should fail for NaN SNR');
catch
end

%% Test 5: Invalid powerScale
cfg2 = cfg;
cfg2.signal.powerScale = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative powerScale');
catch
end

cfg2.signal.powerScale = 0;
try
    ss_validate_config(cfg2);
    error('Should fail for zero powerScale');
catch
end

%% Test 6: Invalid noise variance
cfg2 = cfg;
cfg2.noise.variance = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative noise variance');
catch
end

%% Test 7: Invalid noise uncertainty
cfg2 = cfg;
cfg2.noise.uncertaintyDb = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative uncertaintyDb');
catch
end

%% Test 8: MME requirements
cfg2 = cfg;
cfg2.detectors = {'mme'};
cfg2.receiver.numAntennas = 1;
try
    ss_validate_config(cfg2);
    error('Should fail for MME with 1 antenna');
catch
end

cfg2.receiver.numAntennas = 4;
cfg2.signal.numSamples = 3; % N <= M
try
    ss_validate_config(cfg2);
    error('Should fail for MME with N <= M');
catch
end

%% Test 9: Invalid channel model
cfg2 = cfg;
cfg2.channel.model = 'invalid';
try
    ss_validate_config(cfg2);
    error('Should fail for invalid channel model');
catch
end

%% Test 10: Invalid Rician K
cfg2 = cfg;
cfg2.channel.model = 'rician';
cfg2.channel.ricianK = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative Rician K');
catch
end

%% Test 11: Correlation matrix validation
cfg2 = cfg;
cfg2.receiver.noiseCorrelation = [1 2; 2 1]; % Not PD
try
    ss_validate_config(cfg2);
    error('Should fail for non-PD correlation');
catch
end

cfg2.receiver.noiseCorrelation = [1 0.5; 0.5 1]; % Valid
cfg2.receiver.numAntennas = 2;
cfg2 = ss_validate_config(cfg2); % Should pass

%% Test 12: Non-Hermitian correlation
cfg2 = cfg;
cfg2.receiver.noiseCorrelation = [1 0.5+0.1i; 0.5 1]; % Not Hermitian
try
    ss_validate_config(cfg2);
    error('Should fail for non-Hermitian correlation');
catch
end

%% Test 13: Non-unit diagonal
cfg2 = cfg;
cfg2.receiver.noiseCorrelation = [2 0; 0 1];
try
    ss_validate_config(cfg2);
    error('Should fail for non-unit diagonal');
catch
end

%% Test 14: Invalid detector name
cfg2 = cfg;
cfg2.detectors = {'nonexistent_detector'};
try
    ss_validate_config(cfg2);
    error('Should fail for nonexistent detector');
catch
end

%% Test 15: Empty detectors
cfg2 = cfg;
cfg2.detectors = {};
try
    ss_validate_config(cfg2);
    error('Should fail for empty detectors');
catch
end

%% Test 16: Seed validation
cfg2 = cfg;
cfg2.simulation.seed = -1;
try
    ss_validate_config(cfg2);
    error('Should fail for negative seed');
catch
end

cfg2.simulation.seed = 4294967296; % 2^32
try
    ss_validate_config(cfg2);
    error('Should fail for seed >= 2^32');
catch
end

cfg2.simulation.seed = 1.5;
try
    ss_validate_config(cfg2);
    error('Should fail for non-integer seed');
catch
end

fprintf('All ss_validate_config tests passed.\n');