function stat = ss_eval_detector(detectorName, X, cfg)
%SS_EVAL_DETECTOR Evaluate a detector statistic on received signal.
%
%   stat = ss_eval_detector(detectorName, X, cfg)
%
% Inputs:
%   detectorName - string, name of detector (e.g., 'ed', 'mme', 'glrt')
%   X            - nSamples x nRx received signal matrix
%   cfg          - configuration structure
%
% Outputs:
%   stat         - detection statistic (scalar or vector, larger = more H1 evidence)

    switch lower(detectorName)
        case 'ed'
            stat = ss_stat_ed(X, cfg);
        case 'eme'
            stat = ss_stat_eme(X, cfg);
        case 'norm_eig'
            stat = ss_stat_norm_eig(X, cfg);
        case 'ed_unknown_noise'
            stat = ss_stat_ed_unknown_noise(X, cfg);
        case 'compressed_sensing'
            stat = ss_stat_compressed_sensing(X, cfg);
        case 'mme'
            stat = ss_stat_mme(X, cfg);
        case 'ca_cfar'
            stat = ss_stat_ca_cfar(X, cfg);
        case 'glrt'
            stat = ss_stat_glrt(X, cfg);
        case 'cyclo'
            stat = ss_stat_cyclo(X, cfg);
        case 'moment'
            stat = ss_stat_moment(X, cfg);
        case 'cav'
            stat = ss_stat_cav(X, cfg);
        case 'os_cfar'
            stat = ss_stat_os_cfar(X, cfg);
        case 'me'
            stat = ss_stat_me(X, cfg);
        case 'glrt_unknown'
            stat = ss_stat_glrt_unknown(X, cfg);
        otherwise
            error(sprintf('Unknown detector: %s. Available: ed, eme, mme, norm_eig, ed_unknown_noise, compressed_sensing, ca_cfar, glrt, cyclo, moment, cav, os_cfar, me, glrt_unknown', char(detectorName)));
    end
end
