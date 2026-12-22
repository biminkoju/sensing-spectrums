function coverage = ss_validate_ci_coverage(varargin)
%SS_VALIDATE_CI_COVERAGE Monte Carlo validation of Wilson 95% CI coverage.
%
% Estimates the empirical coverage probability of ss_wilson_interval by
% simulating Binomial(n, p_true) trials many times and checking how often
% the true p_true falls inside the computed 95% CI.
%
%   coverage = ss_validate_ci_coverage()
%   coverage = ss_validate_ci_coverage('pTrue', [0.01 0.05 0.1 0.5], ...
%                                      'nTrials', [100 500 1000 2000], ...
%                                      'nRep', 2000)
%
% Inputs (name-value pairs):
%   pTrue   - vector of true proportions to test (default [0.01, 0.05, 0.1, 0.5])
%   nTrials - vector of trial counts per replication (default [100, 500, 1000, 2000])
%   nRep    - number of Monte Carlo replications per (pTrue, nTrials) pair
%             (default 2000)
%   seed    - RNG seed for reproducibility (default 20261220)
%   z       - normal quantile for CI (default 1.95996398454005 => 95%)
%
% Outputs:
%   coverage - struct with fields:
%     .empirical  - P(nPfa) x P(nTrials) matrix of empirical coverage rates
%     .nominal    - nominal coverage level (e.g., 0.95)
%     .pTrue      - vector of true proportions tested
%     .nTrials    - vector of trial counts tested
%     .nRep       - number of replications
%     .undercover - logical matrix: true where empirical < nominal - 0.01
%     .overcover  - logical matrix: true where empirical > nominal + 0.01

    % Parse name-value arguments
    p = struct('pTrue', [0.01, 0.05, 0.1, 0.5], ...
               'nTrials', [100, 500, 1000, 2000], ...
               'nRep', 2000, ...
               'seed', 20261220, ...
               'z', 1.95996398454005);

    if nargin > 0
        opts = varargin;
        for k = 1:2:length(opts)
            key = lower(opts{k});
            switch key
                case 'ptrue'
                    p.pTrue = str2num(opts{k+1});
                    if isempty(p.pTrue), error('pTrue must be a numeric vector.'); end
                case 'ntrials'
                    p.nTrials = str2num(opts{k+1});
                    if isempty(p.nTrials), error('nTrials must be a numeric vector.'); end
                case 'nrep'
                    p.nRep = str2double(opts{k+1});
                    if isempty(p.nRep) || p.nRep < 10
                        error('nRep must be >= 10.');
                    end
                case 'seed'
                    p.seed = str2double(opts{k+1});
                case 'z'
                    p.z = str2double(opts{k+1});
                otherwise
                    warning('ss_validate_ci_coverage: unknown option %s', opts{k});
            end
        end
    end

    p.pTrue = p.pTrue(:).';
    p.nTrials = p.nTrials(:).';

    rng(p.seed);

    nominal = 0.95;
    nP = numel(p.pTrue);
    nN = numel(p.nTrials);
    empirical = zeros(nP, nN);

    fprintf('=== Wilson 95%% CI Coverage Validation ===\n');
    fprintf('Nominal coverage: %.2f\n', nominal);
    fprintf('Monte Carlo replications per cell: %d\n', p.nRep);
    fprintf('True proportions tested: %s\n', mat2str(p.pTrue));
    fprintf('Trial counts tested: %s\n', mat2str(p.nTrials));
    fprintf('\n');

    for pi = 1:nP
        p_true = p.pTrue(pi);
        for ni = 1:nN
            n_trials = p.nTrials(ni);

            successes = zeros(1, p.nRep);
            for rep = 1:p.nRep
                x = rand(1, n_trials) < p_true;
                successes(rep) = sum(x);
            end

            [lower, upper] = ss_wilson_interval(successes, n_trials * ones(1, p.nRep));
            covers = (lower <= p_true) & (p_true <= upper);
            empirical(pi, ni) = mean(covers);
        end
    end

    undercover = empirical < (nominal - 0.01);
    overcover = empirical > (nominal + 0.01);

    % Print results table
    fprintf('Empirical coverage rates (rows=p_true, cols=n_trials):\n');
    fprintf('        ');
    for ni = 1:nN
        fprintf('  n=%d', p.nTrials(ni));
    end
    fprintf('\n');
    for pi = 1:nP
        flag = undercover(pi, :) | overcover(pi, :);
        if any(flag)
            fprintf('* p=%.3f  ', p.pTrue(pi)); % asterisk flags off-nominal
        else
            fprintf('  p=%.3f  ', p.pTrue(pi));
        end
        for ni = 1:nN
            mark = '';
            if undercover(pi, ni), mark = ' <'; end
            if overcover(pi, ni), mark = ' >'; end
            fprintf('  %.3f%s', empirical(pi, ni), mark);
        end
        fprintf('\n');
    end
    fprintf('\n(*) marks cells where |empirical - nominal| > 0.01\n');
    fprintf('< = undercoverage, > = overcoverage\n\n');

    % Save to CSV
    csvFile = 'results/ci_coverage_validation.csv';
    outDir = fileparts(csvFile);
    if ~isempty(outDir) && exist(outDir, 'dir') ~= 7
        mkdir(outDir);
    end
    fid = fopen(csvFile, 'w');
    fprintf(fid, 'pTrue,nTrials,EmpiricalCoverage,NominalCoverage,Undercovered,Overcovered\n');
    for pi = 1:nP
        for ni = 1:nN
            fprintf(fid, '%.4f,%d,%.4f,%.2f,%d,%d\n', ...
                p.pTrue(pi), p.nTrials(ni), empirical(pi, ni), nominal, ...
                undercover(pi, ni), overcover(pi, ni));
        end
    end
    fclose(fid);
    fprintf('Saved detailed results to: %s\n', csvFile);

    coverage.empirical = empirical;
    coverage.nominal = nominal;
    coverage.pTrue = p.pTrue;
    coverage.nTrials = p.nTrials;
    coverage.nRep = p.nRep;
    coverage.undercover = undercover;
    coverage.overcover = overcover;
end
