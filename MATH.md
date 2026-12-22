# Mathematical Appendix — Spectrum Sensing Detectors

This appendix defines each detector statistic, its decision rule, null/alternative
distributions, and primary reference. All detectors return a real-valued scalar
statistic; the framework decides **H₁ (signal present)** when `statistic > threshold`.

Notation:
- \(X \in \mathbb{C}^{N \times M}\): received matrix, \(N\) time samples, \(M\) antennas.
- \(\sigma_n^2 = \texttt{cfg.noise.variance}\): complex noise variance, \(E[|n|^2] = \sigma_n^2\).
- \(\widehat{R} = \frac{1}{N} X^H X\): spatial sample covariance matrix (\(M \times M\)).
- \(\lambda_1 \ge \lambda_2 \ge \cdots \ge \lambda_M \ge 0\): eigenvalues of \(\widehat{R}\).
- Decision rule: \(T > \gamma \Rightarrow H_1\).

---

## 1. Energy Detector (ED)

File: `ss_stat_ed.m`

\[
T_{\mathrm{ED}} = \frac{1}{NM\sigma_n^2} \sum_{i=1}^{N}\sum_{m=1}^{M} |X_{i,m}|^2
= \frac{\|X\|_F^2}{NM\sigma_n^2}.
\]

- \(H_0\) (noise only): \(T_{\mathrm{ED}} \approx 1\).
- \(H_1\) (signal + noise): \(T_{\mathrm{ED}} > 1\).
- Requires known noise variance \(\sigma_n^2\). Vulnerable to noise uncertainty (SNR wall).

Reference: standard radiometer / energy detection.

---

## 2. Maximum-to-Minimum Eigenvalue (MME)

File: `ss_stat_mme.m`

\[
T_{\mathrm{MME}} = \frac{\lambda_1(\widehat{R})}{\max(\lambda_M(\widehat{R}), \varepsilon)}.
\]

- \(H_0\): noise is spatially white, all eigenvalues \(\approx \sigma_n^2\), so \(T_{\mathrm{MME}} \approx 1\).
- \(H_1\): signal is correlated across antennas, \(\lambda_1 \gg \lambda_M\), so \(T_{\mathrm{MME}} > 1\).
- Requires \(M \ge 2\) antennas and \(N > M\) samples (else \(\widehat{R}\) is rank-deficient).

Reference: maximum-to-minimum eigenvalue detector.

---

## 3. Cell-Averaging CFAR (CA-CFAR)

File: `ss_stat_ca_cfar.m`

Spatial CFAR: each antenna is a "cell". For antenna \(m\) as cell-under-test (CUT):

\[
T_m = \frac{E_m}{\frac{1}{M-1} \sum_{k \ne m} E_k}, \qquad E_m = \frac{1}{N}\sum_{i=1}^N |X_{i,m}|^2,
\]

\[
T_{\mathrm{CA\text{-}CFAR}} = \max_{m=1..M} T_m.
\]

- Designed for radar: one CUT contains the target, reference cells are interference-free.
- In spectrum sensing the signal typically occupies **all** antennas, so references are contaminated and \(T \approx 1\) under \(H_1\) → low \(P_D\). This is by design, not a bug.
- Requires \(M \ge 2\).

Reference: Levanon, "Radar Principles", Ch. 4.

---

## 4. Ordered-Statistic CFAR (OS-CFAR)

File: `ss_stat_os_cfar.m`

Like CA-CFAR but the reference noise estimate is the \(k\)-th ordered reference energy:

\[
T_{\mathrm{OS\text{-}CFAR}} = \max_m \frac{E_m}{E_{(k)}}, \quad E_{(k)} = \text{\(k\)-th smallest of }\{E_k\}_{k\ne m}.
\]

Default \(k = \lfloor (M-1)/2 \rfloor + 1\) (median-ranked reference). Falls back to ED when \(M < 3\).

Reference: Gandhi & Kassam, "CFAR Performance Analysis for Ordered-Statistic CFAR", IEEE Trans. AES, 1988.

---

## 5. Generalized Likelihood Ratio Test — Known Signal (GLRT)

File: `ss_stat_glrt.m`

\(H_0: X = N\), \(H_1: X = s h^H + N\) where \(s\) is the known transmitted waveform (unit power), \(h\) is an unknown \(M \times 1\) channel.

Matched filter per antenna: \(y_m = s^H X_{\cdot m}\). Since \(\|s\|^2 = N\):

\[
T_{\mathrm{GLRT}} = \frac{1}{\sigma_n^2 N^2} \sum_{m=1}^M |s^H X_{\cdot m}|^2.
\]

- \(H_0\): \(T_{\mathrm{GLRT}} \approx \frac{2M}{N}\) (small for large \(N\)).
- \(H_1\): \(T_{\mathrm{GLRT}}\) large when \(s\) aligns with the received signal.
- Requires `cfg.signal.waveform` to be set (the actual transmitted waveform). Falls back to regenerating a waveform if not provided (degraded performance).

Reference: Kay, "Fundamentals of Statistical Signal Processing, Vol. II", Ch. 6.

---

## 6. Cyclostationary Detector (SCF)

File: `ss_stat_cyclo.m`

Exploits cyclostationarity at cycle frequency \(\alpha = 1/\texttt{samplesPerSymbol}\) (symbol rate).

Using the time-smoothing method: split each antenna's signal into overlapping blocks of length \(L\), apply a Hann window, compute the \(N_{\mathrm{FFT}}\)-point FFT \(X_b(f)\), then

\[
\widehat{S}_x^\alpha(f) = \frac{1}{B}\sum_{b=1}^{B} X_b(f + \alpha/2)\, \overline{X_b(f - \alpha/2)},
\]

\[
T_{\mathrm{cyclo}} = \max_{m, f} \frac{|\widehat{S}_{x_m}^\alpha(f)|}{\operatorname{median}_f |\widehat{S}_{x_m}^\alpha(f)|}.
\]

- \(H_0\) (Gaussian noise): no cyclostationarity, \(T \approx 1\).
- \(H_1\) (PSK/QAM): cyclostationary at \(\alpha\), \(T > 1\).
- Falls back to ED when \(N < 64\) (insufficient data for SCF).

Reference: Gardner, "Statistical Spectral Analysis", Ch. 10.

---

## 7. Moment-Based Detector (2nd/4th Moment Ratio)

File: `ss_stat_moment.m`

For complex Gaussian noise: \(E[|x|^4] / (E[|x|^2])^2 = 2\). For PSK/QAM signals the ratio is \(< 2\) (lower kurtosis than Gaussian).

To keep the convention "larger statistic \(\Rightarrow\) more evidence for \(H_1\)":

\[
T_{\mathrm{moment}} = 2 - \frac{E[|X|^4]}{(E[|X|^2])^2}.
\]

- \(H_0\): \(T \approx 0\).
- \(H_1\): \(T > 0\) (positive for constant-modulus / low-kurtosis signals).

Reference: Yucek & Arslan, "A Survey of Spectrum Sensing Algorithms", IEEE Commun. Surveys Tuts., 2009.

---

## 8. Covariance Absolute Value (CAV)

File: `ss_stat_cav.m`

\[
\widehat{R} = \frac{1}{N} X^H X,\qquad
T_{\mathrm{CAV}} = \frac{\sum_{i \ne j} |\widehat{R}_{ij}|}{\sum_i \widehat{R}_{ii}}.
\]

- \(H_0\) (white noise): off-diagonals \(\approx 0\), so \(T_{\mathrm{CAV}} \approx 0\).
- \(H_1\) (correlated signal): off-diagonals nonzero, \(T_{\mathrm{CAV}} > 0\).
- Requires \(M \ge 2\); returns 0 for single antenna.

Reference: Zeng et al., "Covariance Based Signal Detection for Cognitive Radio", IEEE SPAWC 2007.

---

## 9. Maximum Eigenvalue (ME)

File: `ss_stat_me.m`

\[
T_{\mathrm{ME}} = \frac{\lambda_1(\widehat{R})}{\sigma_n^2}.
\]

- \(H_0\): \(\lambda_1 \approx \sigma_n^2\), so \(T_{\mathrm{ME}} \approx 1\).
- \(H_1\): \(\lambda_1 > \sigma_n^2\), so \(T_{\mathrm{ME}} > 1\).
- Requires \(M \ge 2\); falls back to ED for single antenna.

Reference: Cardoso, eigenvalue-based sensing.

---

## 10. GLRT — Unknown Signal (GLRT-U)

File: `ss_stat_glrt_unknown.m`

\(H_0: X = N\) (white noise, all eigenvalues equal). \(H_1: X = S + N\) (signal present, largest eigenvalue dominates).

\[
T_{\mathrm{GLRT\text{-}U}} = \frac{\lambda_1(\widehat{R})}{\left(\prod_{i=1}^{M} \lambda_i(\widehat{R})\right)^{1/M}}.
\]

- \(H_0\): all \(\lambda_i\) equal, \(T \approx 1\).
- \(H_1\): \(\lambda_1\) dominates, \(T > 1\).
- Requires \(M \ge 2\); falls back to ED for single antenna.

Reference: Zeng & Liang, "Spectrum Sensing Algorithms for Cognitive Radio Based on Statistical Covariance", IEEE VTC 2007.

---

## Threshold Calibration

All thresholds are empirical: calibrated from `calibrationTrials` noise-only (\(H_0\)) statistics using the order statistic at the \((1 - P_{FA})\)-quantile, then validated on an independent set of `validationTrials` noise-only trials. Wilson 95% confidence intervals are reported for measured \(P_{FA}\) and \(P_D\).

Decision rule throughout: \(T > \gamma \Rightarrow H_1\).
