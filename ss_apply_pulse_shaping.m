function y = ss_apply_pulse_shaping(x, pulseConfig, sps)
%SS_APPLY_PULSE_SHAPING Apply pulse shaping to symbol sequence.
%
% x: complex baseband samples (already upsampled to sps)
% pulseConfig: struct with enabled, type, rolloff, span
% sps: samples per symbol

    if ~pulseConfig.enabled
        y = x;
        return;
    end

    if strcmp(pulseConfig.type, 'rrc')
        % Generate RRC filter (standalone function)
        p = ss_rrc_pulse(pulseConfig.rolloff, pulseConfig.span, sps);
        % Apply filter (full convolution)
        y = conv(x, p);
        % Remove filter delay (span/2 symbols)
        delay = floor(length(p) / 2);
        y = y(delay + 1 : delay + length(x));
    elseif strcmp(pulseConfig.type, 'rect')
        % Rectangular pulse (no shaping) - already done
        y = x;
    else
        error('Unknown pulse shaping type: %s', pulseConfig.type);
    end

    % Ensure output length matches input
    if length(y) ~= length(x)
        y = y(1:length(x));
    end
end