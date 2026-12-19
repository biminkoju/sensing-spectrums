function runtests(suite)
%RUNTESTS Run test suite for spectrum sensing framework.
%
% Usage:
%   runtests()                    % Run all tests
%   runtests('unit')              % Run unit tests only
%   runtests('integration')       % Run integration tests only
%   runtests('regression')        % Run regression tests only
%   runtests('test_unit_ss_stat_ed')  % Run specific test

    if nargin < 1 || isempty(suite)
        suite = 'all';
    end

    % Add project root and test directories to path
    projectRoot = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(projectRoot));

    switch lower(suite)
        case 'all'
            runtests('unit');
            runtests('integration');
            runtests('regression');
        case 'unit'
            run_test_dir('test/unit');
        case 'integration'
            run_test_dir('test/integration');
        case 'regression'
            run_test_dir('test/regression');
        otherwise
            % Run specific test file
            testFile = suite;
            if ~strends(testFile, '.m')
                testFile = [testFile '.m'];
            end
            if ~isfile(testFile)
                testFile = fullfile('test/unit', testFile);
            end
            if ~isfile(testFile)
                testFile = fullfile('test/integration', testFile);
            end
            if ~isfile(testFile)
                testFile = fullfile('test/regression', testFile);
            end
            if ~isfile(testFile)
                error('Test file not found: %s', suite);
            end
            run_single_test(testFile);
    end
end

function run_test_dir(testDir)
    testFiles = dir(fullfile(testDir, 'test_*.m'));
    fprintf('Running %d tests in %s...\n', numel(testFiles), testDir);
    passed = 0;
    failed = 0;
    for k = 1:numel(testFiles)
        testFile = fullfile(testDir, testFiles(k).name);
        try
            run_single_test(testFile);
            passed = passed + 1;
        catch err
            failed = failed + 1;
            fprintf('  FAILED: %s\n    %s\n', testFiles(k).name, err.message);
        end
    end
    fprintf('%s: %d passed, %d failed\n\n', testDir, passed, failed);
    if failed > 0
        error('%d test(s) failed in %s', failed, testDir);
    end
end

function run_single_test(testFile)
    fprintf('  %s... ', testFile);
    % Run test in clean workspace
    evalc(['run("' testFile '");']);
    fprintf('PASSED\n');
end