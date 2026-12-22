function p = ss_rrc_pulse(rolloff, span, sps)
%SS_RRC_PULSE Root-raised cosine filter coefficients.
%
% rolloff - Roll-off factor (0 to 1)
% span - Filter span in symbols
% sps - Samples per symbol
%
% Returns: filter coefficients (length = span * sps + 1)

    if rolloff < 0 || rolloff > 1
        error('Roll-off must be in [0, 1].');
    end
    if span <= 0 || span ~= floor(span)
        error('Span must be a positive integer.');
    end

    N = span * sps;
    t = (-N/2 : N/2) / sps; % Time indices in symbols
    p = zeros(size(t));

    if rolloff == 0
        % Sinc filter (ideal Nyquist)
        p = sinc(t);
        p(N/2 + 1) = 1; % Handle 0/0 at t=0
    else
        % Root-raised cosine
        pi_t = pi * t;
        four_alpha_t = 4 * rolloff * t;

        % Handle t = 0 case
        idx0 = (t == 0);
        if any(idx0)
            p(idx0) = 1 - rolloff + 4 * rolloff / pi;
        end

        % Handle t = +/- 1/(4*alpha)
        idx_special = abs(abs(four_alpha_t) - 1) < 1e-10;
        if any(idx_special)
            p(idx_special) = rolloff / sqrt(2) * ...
                ((1 + 2/pi) * sin(pi/(4*rolloff)) + (1 - 2/pi) * cos(pi/(4*rolloff)));
        end

        % General case
        idx_general = ~idx0 & ~idx_special;
        if any(idx_general)
            t_g = t(idx_general);
            num = sin(pi_t(idx_general) * (1 - rolloff)) + ...
                  4 * rolloff * t_g .* cos(pi_t(idx_general) * (1 + rolloff));
            den = pi_t(idx_general) .* (1 - (four_alpha_t(idx_general)).^2);
            p(idx_general) = num ./ den;
        end
    end

    % Normalize to unit energy
    p = p / sqrt(sum(abs(p).^2));
end