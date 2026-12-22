function [xRecovered, timingOffsetEst] = ss_timing_recovery(x, sps, cfg)
%SS_TIMING_RECOVERY Gardner timing error detector with interpolator.
%
%   [xRecovered, timingOffsetEst] = ss_timing_recovery(x, sps, cfg)
%
% Recovers symbol timing using the Gardner TED (Timing Error Detector),
% which is decision-directed and works for any linear modulation
% (BPSK, QPSK, etc.) without requiring a known training sequence.
%
% Inputs:
%   x       - received signal, nSamples x nRx matrix (complex baseband)
%   sps     - samples per symbol (integer >= 2)
%   cfg     - configuration structure (optional fields:
%             .timingRecovery.loopBandwidth - loop bandwidth (default 0.01)
%             .timingRecovery.maxOffset - max timing offset in samples (default sps/2)
%             .timingRecovery.interpType - 'linear' or 'farrow' (default 'linear'))
%
% Outputs:
%   xRecovered - timing-corrected signal, nSamples x nRx (aligned to symbol centers)
%   timingOffsetEst - estimated timing offset in samples (scalar)

    if nargin < 2
        error('ss_timing_recovery: x and sps are required.');
    end
    if nargin < 3
        cfg = struct();
    end

    [nSamples, nRx] = size(x);

    % Default timing recovery config
    loopBW = 0.01;
    if isfield(cfg, 'timingRecovery') && isfield(cfg.timingRecovery, 'loopBandwidth') && ...
            ~isempty(cfg.timingRecovery.loopBandwidth)
        loopBW = cfg.timingRecovery.loopBandwidth;
    end
    maxOffset = sps / 2;
    if isfield(cfg, 'timingRecovery') && isfield(cfg.timingRecovery, 'maxOffset') && ...
            ~isempty(cfg.timingRecovery.maxOffset)
        maxOffset = cfg.timingRecovery.maxOffset;
    end
    interpType = 'linear';
    if isfield(cfg, 'timingRecovery') && isfield(cfg.timingRecovery, 'interpType') && ...
            ~isempty(cfg.timingRecovery.interpType)
        interpType = lower(cfg.timingRecovery.interpType);
    end

    % Loop filter parameters (second-order PLL)
    % Damping factor = 1/sqrt(2) for critical damping
    zeta = 1 / sqrt(2);
    K1 = 4 * zeta * loopBW / (1 + 2 * zeta * loopBW + loopBW^2);
    K2 = 4 * loopBW^2 / (1 + 2 * zeta * loopBW + loopBW^2);

    % Initialize timing offset
    tau = 0; % fractional sample offset (in samples)
    nIntegrator = 0; % integrator state for second-order loop

    % Output buffer (same size as input, will be interpolated)
    xRecovered = zeros(nSamples, nRx, 'like', x);
    timingOffsetEst = zeros(nSamples, 1);

    % Symbol indices at sps spacing (we want to sample at symbol centers)
    % We work at the input sample rate and interpolate to find symbol values

    for n = 1:nSamples
        % Compute fractional sample index for current symbol position
        % Symbol k is at sample index k*sps + tau (in 0-based indexing)
        % We process each input sample and decide whether it's a symbol center

        % Find which symbol this sample is closest to
        symIdx = round((n - 1 - tau) / sps);

        % Ideal sample position for this symbol (0-based)
        idealPos = symIdx * sps + tau;

        % Fractional offset from current sample to ideal position
        frac = idealPos - (n - 1);

        % If frac is small, this sample is near a symbol center
        % We accumulate timing error using Gardner TED on symbol decisions

        % Gardner TED: need three samples per symbol period
        % For simplicity, we use a decision-directed approach:
        % - Detect symbol value at current best timing estimate
        % - Compute timing error from early/late samples around symbol center

        if mod(n - 1, sps) == 0
            % We're at a nominal symbol boundary; compute Gardner TED
            % Early sample: n - sps/2, Late sample: n + sps/2
            earlyIdx = n - floor(sps / 2);
            lateIdx = n + floor(sps / 2);

            if earlyIdx >= 1 && lateIdx <= nSamples
                for m = 1:nRx
                    early = x(earlyIdx, m);
                    late = x(lateIdx, m);
                    mid = x(n, m);

                    % Gardner TED: e = Re{(late - early) * conj(mid)}
                    % Decision-directed: use sign of mid as reference
                    midDecision = sign(real(mid)) + 1i * sign(imag(mid));
                    if abs(midDecision) > 0
                        e = real((late - early) * conj(midDecision));
                    else
                        e = real((late - early) * conj(mid));
                    end

                    % Loop filter update
                    nIntegrator = nIntegrator + K2 * e;
                    tau = tau + K1 * e + nIntegrator;

                    % Clamp tau to maxOffset
                    tau = max(-maxOffset, min(maxOffset, tau));
                end
            end
        end

        % Interpolate signal at current timing position
        for m = 1:nRx
            xRecovered(n, m) = ss_interpolate_sample(x(:, m), n - 1 + tau, interpType);
        end

        timingOffsetEst(n) = tau;
    end

end


function y = ss_interpolate_sample(x, idx, interpType)
%SS_INTERPOLATE_SAMPLE Interpolate a single sample at fractional index.
% x: nSamples x 1 vector
% idx: fractional index (0-based)
% interpType: 'linear' or 'farrow'

    nSamples = numel(x);
    idx0 = floor(idx);
    frac = idx - idx0;

    if interpType == 'farrow'
        % Farrow structure: 3-tap cubic interpolation
        % Uses samples at idx0-1, idx0, idx0+1, idx0+2
        idxM1 = idx0 - 1;
        idx0_ = idx0;
        idxP1 = idx0 + 1;
        idxP2 = idx0 + 2;

        xM1 = 0; x0 = 0; xP1 = 0; xP2 = 0;
        if idxM1 >= 0 && idxM1 < nSamples, xM1 = x(idxM1 + 1); end
        if idx0_ >= 0 && idx0_ < nSamples, x0 = x(idx0_ + 1); end
        if idxP1 >= 0 && idxP1 < nSamples, xP1 = x(idxP1 + 1); end
        if idxP2 >= 0 && idxP2 < nSamples, xP2 = x(idxP2 + 1); end

        % Cubic Lagrange coefficients
        c0 = -frac * (1 - frac) * (2 - frac) / 6;
        c1 = (1 + frac) * (1 - frac) * (2 - frac) / 2;
        c2 = -(1 + frac) * frac * (2 - frac) / 2;
        c3 = (1 + frac) * frac * (1 - frac) / 6;

        y = c0 * xM1 + c1 * x0 + c2 * xP1 + c3 * xP2;
    else
        % Linear interpolation
        x0 = 0; x1 = 0;
        if idx0 >= 0 && idx0 < nSamples, x0 = x(idx0 + 1); end
        if idx0 + 1 >= 0 && idx0 + 1 < nSamples, x1 = x(idx0 + 2); end
        y = (1 - frac) * x0 + frac * x1;
    end
end
