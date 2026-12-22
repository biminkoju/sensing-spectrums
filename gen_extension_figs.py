#!/usr/bin/env python3
"""
Generate all figures for the four research extensions:
1. Wideband spectrum sensing
2. Time-varying channels
3. Bayesian/CUSUM sequential detection
4. Parameter sensitivity analysis

Reads CSV files from results/ and outputs PNG figures.
"""
import os
import numpy as np
import matplotlib.pyplot as plt

RESULTS_DIR = 'results'
FIGS_DIR = 'results'

# Colors for detectors
DETECTOR_COLORS = {
    'ed': '#1f77b4', 'mme': '#ff7f0e', 'ca_cfar': '#2ca02c',
    'glrt': '#d62728', 'cyclo': '#9467bd', 'moment': '#8c564b',
    'cav': '#e377c2', 'os_cfar': '#7f7f7f', 'me': '#bcbd22', 'glrt_unknown': '#17becf'
}

DETECTORS = ['ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment',
             'cav', 'os_cfar', 'me', 'glrt_unknown']

def load_csv(path):
    """Load CSV with header."""
    if not os.path.exists(path):
        return None
    data = np.genfromtxt(path, delimiter=',', names=True, dtype=None, encoding=None)
    return data

def save_fig(fig, name):
    path = os.path.join(FIGS_DIR, name)
    fig.savefig(path, dpi=100, bbox_inches='tight')
    plt.close(fig)
    print(f'Saved {path}')


# ============================================================
# 1. WIDEBAND SPECTRUM SENSING FIGURES
# ============================================================

def gen_wideband_figures():
    csv_path = os.path.join(RESULTS_DIR, 'wideband_sweep.csv')
    if not os.path.exists(csv_path):
        print(f'Skipping wideband figures: {csv_path} not found')
        return

    data = load_csv(csv_path)
    if data is None:
        print('Skipping wideband figures: empty CSV')
        return

    modulations = list(set(data['Modulation']))
    band_counts = list(set(data['BandCount']))
    snrs = sorted(list(set(data['SNR_dB'])))

    # Figure 1: Pd vs BandCount for each detector at SNR=0
    fig, ax = plt.subplots(figsize=(10, 6))
    snr_0 = snrs[np.argmin(np.abs(np.array(snrs) - 0))]
    for det in DETECTORS:
        pds = []
        for bc in band_counts:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['BandCount'] == bc) & \
                   (data['SNR_dB'] == snr_0) & \
                   (data['Detector'] == det)
            if np.any(mask):
                pds.append(np.mean(data['Pd'][mask]))
            else:
                pds.append(np.nan)
        ax.plot(band_counts, pds, 'o-', label=det,
                color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
    ax.set_xlabel('Number of Bands')
    ax.set_ylabel('P_D')
    ax.set_title(f'Pd vs Number of Bands (SNR={snr_0} dB, {modulations[0]})')
    ax.set_ylim(0, 1.05)
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_wideband_pd_vs_bands.png')

    # Figure 2: Pd vs SNR for each detector at max bands
    fig, ax = plt.subplots(figsize=(10, 6))
    max_bands = max(band_counts)
    for det in DETECTORS:
        pds = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['BandCount'] == max_bands) & \
                   (data['SNR_dB'] == snr) & \
                   (data['Detector'] == det)
            if np.any(mask):
                pds.append(np.mean(data['Pd'][mask]))
            else:
                pds.append(np.nan)
        ax.plot(snrs, pds, 'o-', label=det,
                color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('P_D')
    ax.set_title(f'Pd vs SNR ({max_bands} Bands, {modulations[0]})')
    ax.set_ylim(0, 1.05)
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_wideband_pd_vs_snr.png')

    # Figure 3: Occupancy rate vs SNR
    fig, ax = plt.subplots(figsize=(10, 6))
    for bc in band_counts:
        occ_rates = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['BandCount'] == bc) & \
                   (data['SNR_dB'] == snr)
            if np.any(mask):
                occ_rates.append(np.mean(data['Occupied'][mask]))
            else:
                occ_rates.append(np.nan)
        ax.plot(snrs, occ_rates, 'o-', label=f'{bc} bands', linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('Occupancy Rate')
    ax.set_title(f'Spectrum Occupancy vs SNR ({modulations[0]})')
    ax.set_ylim(0, 1.05)
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_wideband_occupancy.png')


# ============================================================
# 2. TIME-VARYING CHANNELS FIGURES
# ============================================================

def gen_time_varying_figures():
    csv_path = os.path.join(RESULTS_DIR, 'time_varying.csv')
    if not os.path.exists(csv_path):
        print(f'Skipping time-varying figures: {csv_path} not found')
        return

    data = load_csv(csv_path)
    if data is None:
        print('Skipping time-varying figures: empty CSV')
        return

    modulations = list(set(data['Modulation']))
    models = list(set(data['Model']))
    dopplers = sorted(list(set(data['Doppler_Hz'])))
    snrs = sorted(list(set(data['SNR_dB'])))

    # Figure 1: Pd vs Doppler for each detector at SNR=0, block model
    fig, ax = plt.subplots(figsize=(10, 6))
    snr_0 = snrs[np.argmin(np.abs(np.array(snrs) - 0))]
    for det in DETECTORS:
        pds = []
        for dop in dopplers:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['Model'] == 'block') & \
                   (data['Doppler_Hz'] == dop) & \
                   (data['SNR_dB'] == snr_0) & \
                   (data['Detector'] == det)
            if np.any(mask):
                pds.append(np.mean(data['Pd'][mask]))
            else:
                pds.append(np.nan)
        ax.plot(dopplers, pds, 'o-', label=det,
                color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
    ax.set_xlabel('Doppler Spread (Hz)')
    ax.set_ylabel('P_D')
    ax.set_title(f'Pd vs Doppler Spread (SNR={snr_0} dB, Block Fading, {modulations[0]})')
    ax.set_ylim(0, 1.05)
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_time_varying_pd_vs_doppler.png')

    # Figure 2: Pd vs SNR for each model at Doppler=100
    fig, ax = plt.subplots(figsize=(10, 6))
    dop_100 = dopplers[np.argmin(np.abs(np.array(dopplers) - 100))] if dopplers else dopplers[0]
    for model in models:
        pds = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['Model'] == model) & \
                   (data['Doppler_Hz'] == dop_100) & \
                   (data['SNR_dB'] == snr)
            if np.any(mask):
                pds.append(np.mean(data['Pd'][mask]))
            else:
                pds.append(np.nan)
        ax.plot(snrs, pds, 'o-', label=model, linewidth=2, markersize=6)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('P_D')
    ax.set_title(f'Pd vs SNR by Channel Model (Doppler={dop_100} Hz, {modulations[0]})')
    ax.set_ylim(0, 1.05)
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_time_varying_pd_by_model.png')

    # Figure 3: Doppler impact across detectors (heatmap-like)
    fig, axes = plt.subplots(2, 5, figsize=(15, 6))
    axes = axes.flatten()
    snr_0 = snrs[np.argmin(np.abs(np.array(snrs) - 0))]
    for i, det in enumerate(DETECTORS):
        ax = axes[i]
        pds_matrix = []
        for md in models:
            row = []
            for dop in dopplers:
                mask = (data['Modulation'] == modulations[0]) & \
                       (data['Model'] == md) & \
                       (data['Doppler_Hz'] == dop) & \
                       (data['SNR_dB'] == snr_0) & \
                       (data['Detector'] == det)
                if np.any(mask):
                    row.append(np.mean(data['Pd'][mask]))
                else:
                    row.append(np.nan)
            pds_matrix.append(row)
        pds_matrix = np.array(pds_matrix)
        im = ax.imshow(pds_matrix, aspect='auto', cmap='viridis', vmin=0, vmax=1)
        ax.set_xticks(range(len(dopplers)))
        ax.set_xticklabels([str(int(d)) for d in dopplers], rotation=45)
        ax.set_yticks(range(len(models)))
        ax.set_yticklabels(models)
        ax.set_title(det.upper(), fontsize=9)
    fig.suptitle(f'Pd Heatmap vs Doppler × Channel Model (SNR={snr_0} dB, {modulations[0]})')
    fig.colorbar(im, ax=axes.ravel().tolist(), label='P_D')
    plt.tight_layout()
    save_fig(fig, 'fig_time_varying_heatmap.png')


# ============================================================
# 3. BAYESIAN/CUSUM SEQUENTIAL DETECTION FIGURES
# ============================================================

def gen_bayesian_figures():
    csv_path = os.path.join(RESULTS_DIR, 'bayesian_sequential.csv')
    if not os.path.exists(csv_path):
        print(f'Skipping Bayesian figures: {csv_path} not found')
        return

    data = load_csv(csv_path)
    if data is None:
        print('Skipping Bayesian figures: empty CSV')
        return

    modulations = list(set(data['Modulation']))
    snrs = sorted(list(set(data['SNR_dB'])))

    # Figure 1: Average samples to decision vs SNR for Bayesian vs CUSUM vs Fixed
    fig, axes = plt.subplots(1, 2, figsize=(14, 6))
    snr_0 = snrs[np.argmin(np.abs(np.array(snrs) - 0))]

    # Left: Avg samples
    for det in DETECTORS[:5]:  # first 5 detectors
        bayes_samples = []
        cusum_samples = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['SNR_dB'] == snr) & \
                   (data['Detector'] == det)
            if np.any(mask):
                bayes_samples.append(np.mean(data['BayesAvgSamples'][mask]))
                cusum_samples.append(np.mean(data['CUSUMAvgSamples'][mask]))
            else:
                bayes_samples.append(np.nan)
                cusum_samples.append(np.nan)
        axes[0].plot(snrs, bayes_samples, 'o-', label=f'{det} (Bayes)',
                     color=DETECTOR_COLORS.get(det, '#000000'), linewidth=1.5)
        axes[0].plot(snrs, cusum_samples, 's--', label=f'{det} (CUSUM)',
                     color=DETECTOR_COLORS.get(det, '#000000'), alpha=0.5, linewidth=1.5)
    axes[0].set_xlabel('SNR (dB)')
    axes[0].set_ylabel('Avg Samples to Decision')
    axes[0].set_title(f'Avg Samples vs SNR ({modulations[0]})')
    axes[0].grid(True, alpha=0.3)
    axes[0].legend(fontsize=7, loc='best')

    # Right: Pd comparison
    for det in DETECTORS[:5]:
        bayes_pd = []
        fixed_pd = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['SNR_dB'] == snr) & \
                   (data['Detector'] == det)
            if np.any(mask):
                bayes_pd.append(np.mean(data['BayesPd'][mask]))
                fixed_pd.append(np.mean(data['FixedPd'][mask]))
            else:
                bayes_pd.append(np.nan)
                fixed_pd.append(np.nan)
        axes[1].plot(snrs, bayes_pd, 'o-', label=f'{det} (Bayes)',
                     color=DETECTOR_COLORS.get(det, '#000000'), linewidth=1.5)
        axes[1].plot(snrs, fixed_pd, 's--', label=f'{det} (Fixed)',
                     color=DETECTOR_COLORS.get(det, '#000000'), alpha=0.5, linewidth=1.5)
    axes[1].set_xlabel('SNR (dB)')
    axes[1].set_ylabel('P_D')
    axes[1].set_title(f'Pd vs SNR: Sequential vs Fixed ({modulations[0]})')
    axes[1].set_ylim(0, 1.05)
    axes[1].grid(True, alpha=0.3)
    axes[1].legend(fontsize=7, loc='best')

    plt.tight_layout()
    save_fig(fig, 'fig_bayesian_sequential.png')

    # Figure 2: Sample savings (Bayesian vs Fixed)
    fig, ax = plt.subplots(figsize=(10, 6))
    for det in DETECTORS[:5]:
        savings = []
        for snr in snrs:
            mask = (data['Modulation'] == modulations[0]) & \
                   (data['SNR_dB'] == snr) & \
                   (data['Detector'] == det)
            if np.any(mask):
                b = np.mean(data['BayesAvgSamples'][mask])
                c = np.mean(data['CUSUMAvgSamples'][mask])
                savings.append(min(b, c))  # best sequential
            else:
                savings.append(np.nan)
        ax.plot(snrs, savings, 'o-', label=det,
                color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('Avg Samples (Best Sequential)')
    ax.set_title(f'Sequential Detection Sample Efficiency ({modulations[0]})')
    ax.grid(True, alpha=0.3)
    ax.legend(fontsize=8, loc='best')
    save_fig(fig, 'fig_bayesian_samples.png')


# ============================================================
# 4. PARAMETER SENSITIVITY FIGURES
# ============================================================

def gen_sensitivity_figures():
    # Find all sensitivity CSV files
    sens_files = [f for f in os.listdir(RESULTS_DIR)
                  if f.startswith('sensitivity_') and f.endswith('.csv')]
    if not sens_files:
        print('Skipping sensitivity figures: no sensitivity CSV files found')
        return

    for sens_file in sens_files:
        csv_path = os.path.join(RESULTS_DIR, sens_file)
        data = load_csv(csv_path)
        if data is None:
            continue

        # Extract parameter name from filename
        param_name = sens_file.replace('sensitivity_', '').replace('.csv', '')
        modulations = list(set(data['Modulation']))
        param_vals = sorted(list(set(data[param_name])))

        # Figure: Pd vs parameter value for each detector
        fig, ax = plt.subplots(figsize=(10, 6))
        for det in DETECTORS:
            pds = []
            for val in param_vals:
                mask = (data['Modulation'] == modulations[0]) & \
                       (data[param_name] == val) & \
                       (data['Detector'] == det)
                if np.any(mask):
                    pds.append(np.mean(data['Pd'][mask]))
                else:
                    pds.append(np.nan)
            ax.plot(param_vals, pds, 'o-', label=det,
                    color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
        ax.set_xlabel(param_name)
        ax.set_ylabel('P_D')
        ax.set_title(f'Parameter Sensitivity: {param_name} ({modulations[0]})')
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=8, loc='best')
        save_fig(fig, f'fig_sensitivity_{param_name}.png')

        # Figure: Pfa vs parameter value
        fig, ax = plt.subplots(figsize=(10, 6))
        target_pfa = None
        for det in DETECTORS:
            pfas = []
            for val in param_vals:
                mask = (data['Modulation'] == modulations[0]) & \
                       (data[param_name] == val) & \
                       (data['Detector'] == det)
                if np.any(mask):
                    pfas.append(np.mean(data['Pfa'][mask]))
                else:
                    pfas.append(np.nan)
            ax.plot(param_vals, pfas, 'o-', label=det,
                    color=DETECTOR_COLORS.get(det, '#000000'), linewidth=2)
        ax.set_xlabel(param_name)
        ax.set_ylabel('P_FA')
        ax.set_title(f'Parameter Sensitivity: P_FA vs {param_name} ({modulations[0]})')
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=8, loc='best')
        save_fig(fig, f'fig_sensitivity_pfa_{param_name}.png')


# ============================================================
# MAIN
# ============================================================

if __name__ == '__main__':
    print('Generating extension figures...')
    gen_wideband_figures()
    gen_time_varying_figures()
    gen_bayesian_figures()
    gen_sensitivity_figures()
    print('Done.')
