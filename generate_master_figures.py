#!/usr/bin/env python3
"""
Generate all master research sweep figures with clean, publication-ready styling.
Run after master_research_sweep.m completes.
Reads CSV files from results/sweeps/ and saves PNGs to results/figs/.

Styling guidelines:
- Distinct, colorblind-safe palette (max 10 detectors per plot)
- No more than 6 detectors per axes to avoid clutter
- Legends inside plot area or to the right, never offscreen
- Font sizes >= 10 for axis labels, >= 8 for legends
- Grid lines light and subtle
- Figure sizes sized for content (wide for multi-panel, tall for single)
"""

import os
import glob
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib import rcParams

# ── Global style ──────────────────────────────────────────────────────────────
rcParams.update({
    'font.size': 10,
    'axes.titlesize': 11,
    'axes.labelsize': 10,
    'xtick.labelsize': 9,
    'ytick.labelsize': 9,
    'legend.fontsize': 8,
    'figure.titlesize': 12,
    'grid.alpha': 0.3,
    'grid.linestyle': '--',
    'grid.linewidth': 0.5,
    'axes.linewidth': 0.8,
    'lines.linewidth': 2.0,
    'lines.markersize': 5,
    'savefig.dpi': 150,
    'savefig.bbox': 'tight',
    'savefig.pad_inches': 0.1,
})

RESULTS_DIR = 'results/sweeps'
FIGS_DIR = 'results/figs'
os.makedirs(FIGS_DIR, exist_ok=True)

# ── Colorblind-safe palette (10 distinct colors) ─────────────────────────────
PALETTE = [
    '#0072B2',  # blue
    '#D55E00',  # vermillion
    '#009E73',  # bluish-green
    '#CC79A7',  # reddish-purple
    '#F0E442',  # yellow
    '#56B4E9',  # sky blue
    '#E69F00',  # orange
    '#0072B2',  # repeat if needed
    '#999999',  # gray
    '#000000',  # black
]

# Line styles to further distinguish detectors when colors repeat
LINE_STYLES = ['-', '--', '-.', ':', '-', '--', '-.', ':', '-', '--']
MARKERS = ['o', 's', '^', 'D', 'v', '<', '>', 'p', '*', 'h']

DETECTOR_ORDER = [
    'ed', 'eme', 'mme', 'norm_eig', 'ed_unknown_noise',
    'compressed_sensing', 'ca_cfar', 'glrt', 'cyclo', 'moment',
    'cav', 'os_cfar', 'me', 'glrt_unknown',
]

def detector_style(index):
    """Return (color, linestyle, marker) for a detector by index."""
    i = index % len(PALETTE)
    return PALETTE[i], LINE_STYLES[i], MARKERS[i]

def detector_color(det_name):
    """Return color for a detector name."""
    try:
        idx = DETECTOR_ORDER.index(det_name.lower().strip())
    except ValueError:
        idx = len(DETECTOR_ORDER)
    return PALETTE[idx % len(PALETTE)]

def load_csv(name):
    """Load a sweep CSV file if it exists."""
    path = os.path.join(RESULTS_DIR, f'{name}.csv')
    if os.path.exists(path):
        return np.genfromtxt(path, delimiter=',', names=True, encoding=None)
    return None

def save_fig(fig, name):
    """Save figure in PNG and PDF."""
    fig.savefig(os.path.join(FIGS_DIR, f'{name}.png'), dpi=150)
    fig.savefig(os.path.join(FIGS_DIR, f'{name}.pdf'))
    plt.close(fig)
    print(f'  Saved: {name}')

def clean_ax(ax):
    """Remove top/right spines, add subtle grid."""
    ax.spines['top'].set_visible(False)
    ax.spines['right'].set_visible(False)
    ax.grid(True, alpha=0.3, axis='both', which='major')

def safe_legend(ax, loc='best', ncol=1, fontsize=8, bbox_to_anchor=None):
    """Add legend with safe placement."""
    if bbox_to_anchor:
        ax.legend(loc=loc, bbox_to_anchor=bbox_to_anchor,
                 fontsize=fontsize, ncol=ncol, framealpha=0.9,
                 edgecolor='gray', facecolor='white')
    else:
        ax.legend(loc=loc, fontsize=fontsize, ncol=ncol,
                 framealpha=0.9, edgecolor='gray', facecolor='white')

# ============================================================================
# Figure 1: Pd vs SNR for all detectors (split into 2 panels if >6 detectors)
# ============================================================================
def fig_pd_vs_snr():
    data = load_csv('modulation_bpsk')
    if data is None:
        print('  Skipping Pd vs SNR: no modulation data')
        return

    snr = data['snrDb']
    pd_keys = [k for k in data.dtype.names if k.startswith('pd_')]
    det_names = [k[3:] for k in pd_keys]

    # Split into chunks of max 6 detectors per figure
    chunk_size = 6
    for ci in range(0, len(det_names), chunk_size):
        chunk = det_names[ci:ci+chunk_size]
        chunk_keys = [f'pd_{d}' for d in chunk]
        fig, ax = plt.subplots(figsize=(8, 5))

        for i, (det, key) in enumerate(zip(chunk, chunk_keys)):
            color, ls, mk = detector_style(i)
            y = data[key]
            if not np.all(np.isnan(y)):
                ax.plot(snr, y, label=det, color=color, linestyle=ls,
                       marker=mk, markevery=max(1, len(snr)//8),
                       linewidth=1.8, markersize=4)

        ax.set_xlabel('SNR (dB)')
        ax.set_ylabel('P_D')
        ax.set_title(f'P_D vs SNR (BPSK) — Detectors {ci+1}-{min(ci+chunk_size, len(det_names))}')
        ax.set_ylim([0, 1.05])
        ax.set_xlim([snr.min(), snr.max()])
        clean_ax(ax)
        safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
                   ncol=1, fontsize=8)
        plt.tight_layout(rect=[0, 0, 0.78, 1])  # leave room for legend
        save_fig(fig, f'pd_vs_snr_chunk{ci//chunk_size+1}')

# ============================================================================
# Figure 2: Multi-SNR ROC Curves (2x2 grid)
# ============================================================================
def fig_multi_snr_roc():
    snr_points = [-20, -10, 0, 10]
    fig, axes = plt.subplots(2, 2, figsize=(12, 10))
    axes = axes.flatten()

    for idx, snr in enumerate(snr_points):
        data = load_csv(f'roc_snr_{snr}db')
        ax = axes[idx]

        if data is None:
            ax.text(0.5, 0.5, 'No data', ha='center', va='center',
                   transform=ax.transAxes)
            ax.set_title(f'SNR = {snr} dB')
            continue

        pfa_keys = [k for k in data.dtype.names if k.startswith('pfa_')]
        pd_keys  = [k for k in data.dtype.names if k.startswith('pd_')]

        for pfa_k, pd_k in zip(pfa_keys, pd_keys):
            det_name = pfa_k[4:]
            i = DETECTOR_ORDER.index(det_name.lower()) if det_name.lower() in DETECTOR_ORDER else 0
            color, ls, mk = detector_style(i)
            ax.plot(data[pfa_k], data[pd_k], label=det_name, color=color,
                   linestyle=ls, marker=mk, markevery=max(1, len(data)//6),
                   linewidth=1.6, markersize=3)

        ax.plot([0, 1], [0, 1], 'k--', alpha=0.4, linewidth=1, label='Random')
        ax.set_xlabel('P_FA')
        ax.set_ylabel('P_D')
        ax.set_title(f'SNR = {snr} dB')
        ax.set_xlim([0, 1])
        ax.set_ylim([0, 1])
        clean_ax(ax)
        safe_legend(ax, loc='lower right', ncol=1, fontsize=7)

    plt.suptitle('ROC Curves at Multiple SNR Points', fontsize=12, y=1.02)
    plt.tight_layout()
    save_fig(plt.gcf(), 'roc_multi_snr')

# ============================================================================
# Figure 3: Pareto Frontier (Pd vs Complexity) — scatter
# ============================================================================
def fig_pareto_frontier():
    data = load_csv('pareto_frontier')
    if data is None:
        print('  Skipping Pareto: no data')
        return

    fig, ax = plt.subplots(figsize=(8, 6))

    pd_keys = [k for k in data.dtype.names if k.startswith('pd_')]
    for i, key in enumerate(pd_keys):
        det_name = key[3:]
        color, ls, mk = detector_style(i)
        pd_val = data[key][0]
        flops_key = f'flops_{det_name}'
        if flops_key in data.dtype.names:
            flops_val = data[flops_key][0]
            ax.scatter(flops_val, pd_val, s=120, label=det_name,
                      color=color, marker=mk, edgecolor='black', linewidth=0.5, zorder=3)
            ax.annotate(det_name, (flops_val, pd_val), xytext=(6, 6),
                       textcoords='offset points', fontsize=7)

    ax.set_xlabel('FLOPs per Trial')
    ax.set_ylabel('P_D at 0 dB SNR')
    ax.set_title('Pareto Frontier: Detection vs Computational Cost')
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'pareto_frontier')

# ============================================================================
# Figure 4: Low-SNR Waterfall (−35 to −10 dB)
# ============================================================================
def fig_low_snr_waterfall():
    snr_points = [-35, -30, -25, -20, -15, -10]
    fig, ax = plt.subplots(figsize=(8, 5))

    plotted = False
    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for snr in snr_points:
            data = load_csv(f'low_snr_{snr}db')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(snr)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4)
            plotted = True

    if plotted:
        ax.set_xlabel('SNR (dB)')
        ax.set_ylabel('P_D')
        ax.set_title('Low-SNR Waterfall: Detector Sensitivity')
        ax.set_xlim([-37, -8])
        ax.set_ylim([0, 1.05])
        clean_ax(ax)
        safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
                   ncol=1, fontsize=8)
        plt.tight_layout(rect=[0, 0, 0.78, 1])
        save_fig(fig, 'low_snr_waterfall')
    else:
        plt.close(fig)
        print('  Skipping low-SNR waterfall: no data')

# ============================================================================
# Figure 5: Timing Recovery Ablation
# ============================================================================
def fig_timing_ablation():
    offsets = [0.5, 1.0, 2.0]
    states = ['off', 'on']

    fig, axes = plt.subplots(1, len(offsets), figsize=(15, 4.5),
                            sharey=True)
    if len(offsets) == 1:
        axes = [axes]

    for idx, toff in enumerate(offsets):
        ax = axes[idx]
        x_labels = []
        y_vals = []
        bar_colors = []

        for state in states:
            data = load_csv(f'timing_ablation_off{toff}_{state}')
            if data is None:
                continue
            pd_keys = [k for k in data.dtype.names if k.startswith('pd_')]
            for key in pd_keys:
                det_name = key[3:]
                x_labels.append(f'{det_name}\\n{state}')
                y_vals.append(data[key][0])
                i = DETECTOR_ORDER.index(det_name.lower()) if det_name.lower() in DETECTOR_ORDER else 0
                bar_colors.append(PALETTE[i % len(PALETTE)])

        if y_vals:
            bars = ax.bar(range(len(y_vals)), y_vals, color=bar_colors,
                         edgecolor='black', linewidth=0.4, width=0.6)
            ax.set_xticks(range(len(x_labels)))
            ax.set_xticklabels(x_labels, rotation=45, ha='right', fontsize=7)
            ax.set_title(f'Offset = {toff} samples')
            ax.set_ylim([0, 1.05])
            clean_ax(ax)
            if idx == 0:
                ax.set_ylabel('P_D')

    plt.suptitle('Timing Recovery Ablation: On vs Off', fontsize=12, y=1.02)
    plt.tight_layout()
    save_fig(plt.gcf(), 'timing_recovery_ablation')

# ============================================================================
# Figure 6: Sensing Time Trade-off
# ============================================================================
def fig_sensing_time_tradeoff():
    sample_sizes = [32, 64, 128, 256, 512, 1024, 2048]
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for ns in sample_sizes:
            data = load_csv(f'sensing_time_numSamples_{ns}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(ns)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4, markevery=2)

    ax.set_xlabel('Number of Samples (Sensing Time)')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Sensing Time vs Detection Performance')
    ax.set_xscale('log', base=2)
    ax.set_ylim([0, 1.05])
    ax.set_xticks(sample_sizes)
    ax.set_xticklabels(sample_sizes)
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'sensing_time_tradeoff')

# ============================================================================
# Figure 7: Statistical Power Analysis
# ============================================================================
def fig_statistical_power():
    data = load_csv('statistical_power_analysis')
    if data is None:
        print('  Skipping power analysis: no data')
        return

    fig, ax1 = plt.subplots(figsize=(8, 5))

    n_trials = data['nTrials']
    power = data['power']
    ci_width = data['ciWidth']

    ax1.plot(n_trials, power, 'o-', color='#0072B2', linewidth=2.5,
             markersize=6, label='Statistical Power')
    ax1.set_xlabel('Number of Trials')
    ax1.set_ylabel('Power (detect ΔPd=0.05)', color='#0072B2')
    ax1.tick_params(axis='y', labelcolor='#0072B2')
    ax1.set_ylim([0, 1.05])
    clean_ax(ax1)

    ax2 = ax1.twinx()
    ax2.plot(n_trials, ci_width, 's-', color='#D55E00', linewidth=2.5,
             markersize=6, label='95% CI Width')
    ax2.set_ylabel('CI Width', color='#D55E00')
    ax2.tick_params(axis='y', labelcolor='#D55E00')

    ax1.set_title('Statistical Power vs Number of Trials')
    # Combined legend
    lines1, labels1 = ax1.get_legend_handles_labels()
    lines2, labels2 = ax2.get_legend_handles_labels()
    ax1.legend(lines1 + lines2, labels1 + labels2, loc='center right',
              fontsize=8, framealpha=0.9)
    plt.tight_layout()
    save_fig(fig, 'statistical_power_analysis')

# ============================================================================
# Figure 8: Channel Coherence (Doppler)
# ============================================================================
def fig_channel_coherence():
    dopplers = [10, 50, 100, 200, 500]
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for fd in dopplers:
            data = load_csv(f'coherence_doppler_{fd}hz')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(fd)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Doppler Spread (Hz)')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Channel Coherence: Detection vs Doppler Spread')
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'channel_coherence_doppler')

# ============================================================================
# Figure 9: Edge Cases (bar chart)
# ============================================================================
def fig_edge_cases():
    edge_cases = ['edge_snr_minus30', 'edge_snr_plus30', 'edge_single_sample',
                  'edge_uncertainty_3db', 'edge_uncertainty_5db']
    labels = ['SNR=-30 dB', 'SNR=+30 dB', 'Single Sample', 'Uncert.=3 dB', 'Uncert.=5 dB']

    fig, ax = plt.subplots(figsize=(10, 5))

    x = np.arange(len(edge_cases))
    width = 0.13
    n_dets = min(6, len(DETECTOR_ORDER))  # max 6 for clarity

    for i in range(n_dets):
        det_name = DETECTOR_ORDER[i]
        color, _, _ = detector_style(i)
        ys = []
        for ec in edge_cases:
            data = load_csv(ec)
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                ys.append(data[f'pd_{det_name}'][0])
            else:
                ys.append(np.nan)
        if not np.all(np.isnan(ys)):
            ax.bar(x + i * width - width*n_dets/2, ys, width,
                  label=det_name, color=color, edgecolor='black', linewidth=0.3)

    ax.set_xlabel('Edge Case Condition')
    ax.set_ylabel('P_D')
    ax.set_title('Edge Case Performance')
    ax.set_xticks(x)
    ax.set_xticklabels(labels, rotation=15, ha='right', fontsize=8)
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'edge_cases_performance')

# ============================================================================
# Figure 10: Multi-PU Overlap
# ============================================================================
def fig_multi_pu_overlap():
    overlaps = [0.0, 0.25, 0.5, 0.75, 1.0]
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for ov in overlaps:
            data = load_csv(f'multipu_overlap_{int(ov*100)}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(ov * 100)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Temporal Overlap Between PUs (%)')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Multi-Primary User Overlap')
    ax.set_ylim([0, 1.05])
    ax.set_xticks([0, 25, 50, 75, 100])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'multi_pu_overlap')

# ============================================================================
# Figure 11: Adversarial Security
# ============================================================================
def fig_adversarial_security():
    attack_types = ['smart_jammer', 'spoofing_attack', 'adversarial_interference']
    attack_labels = ['Smart Jammer', 'Spoofing Attack', 'Adversarial Interference']

    fig, axes = plt.subplots(1, 3, figsize=(14, 4.5), sharey=True)

    for ai, (attack, label) in enumerate(zip(attack_types, attack_labels)):
        ax = axes[ai]
        clean = load_csv('baseline_experiment')
        attack_data = load_csv(attack)

        if clean is None or attack_data is None:
            ax.text(0.5, 0.5, 'No data', ha='center', va='center',
                   transform=ax.transAxes)
            ax.set_title(label)
            continue

        snr_idx = 0
        det_names = []
        clean_pd = []
        attack_pd = []

        for det in clean.dtype.names:
            if det.startswith('pd_'):
                dn = det[3:]
                det_names.append(dn)
                clean_pd.append(clean[det][snr_idx])
                pd_key = f'pd_{dn}'
                if pd_key in attack_data.dtype.names:
                    attack_pd.append(attack_data[pd_key][snr_idx])
                else:
                    attack_pd.append(np.nan)

        x = np.arange(len(det_names))
        width = 0.35

        for i, dn in enumerate(det_names):
            color, _, _ = detector_style(DETECTOR_ORDER.index(dn.lower())
                                        if dn.lower() in DETECTOR_ORDER else 0)
            ax.bar(i - width/2, clean_pd[i], width/2,
                  color=color, alpha=0.7, edgecolor='black', linewidth=0.3)
            if not np.isnan(attack_pd[i]):
                ax.bar(i + width/2, attack_pd[i], width/2,
                      color=color, alpha=0.3, edgecolor='black', linewidth=0.3,
                      hatch='//')

        ax.set_xticks(x)
        ax.set_xticklabels(det_names, rotation=45, ha='right', fontsize=7)
        ax.set_title(label)
        ax.set_ylim([0, 1.05])
        clean_ax(ax)
        if ai == 0:
            ax.set_ylabel('P_D')

    # Custom legend
    from matplotlib.patches import Patch
    from matplotlib.colors import to_rgba
    legend_elements = [
        Patch(facecolor='#0072B2', alpha=0.7, edgecolor='black',
             label='Clean'),
        Patch(facecolor='#0072B2', alpha=0.3, edgecolor='black', hatch='//',
             label='Under Attack'),
    ]
    fig.legend(handles=legend_elements, loc='lower center', ncol=2,
              fontsize=8, framealpha=0.9)

    plt.suptitle('Adversarial Security: Detection Under Attack', fontsize=12, y=1.02)
    plt.tight_layout(rect=[0, 0.05, 1, 0.95])
    save_fig(fig, 'adversarial_security')

# ============================================================================
# Figure 12: Wideband Occupancy
# ============================================================================
def fig_wideband_occupancy():
    band_counts = [4, 8, 12, 16]
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for nb in band_counts:
            data = load_csv(f'wideband_{nb}_bands')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(nb)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Number of Frequency Bands')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Wideband Spectrum Sensing')
    ax.set_ylim([0, 1.05])
    ax.set_xticks(band_counts)
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'wideband_occupancy')

# ============================================================================
# Figure 13: Multi-User Fusion
# ============================================================================
def fig_multi_user_fusion():
    fusion_rules = ['or', 'and', 'majority']
    fig, ax = plt.subplots(figsize=(8, 5))

    x = np.arange(len(fusion_rules))
    width = 0.13
    n_dets = min(6, len(DETECTOR_ORDER))

    for i in range(n_dets):
        det_name = DETECTOR_ORDER[i]
        color, _, _ = detector_style(i)
        ys = []
        for rule in fusion_rules:
            data = load_csv(f'fusion_{rule}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                ys.append(data[f'pd_{det_name}'][0])
            else:
                ys.append(np.nan)
        if not np.all(np.isnan(ys)):
            ax.bar(x + i * width - width*n_dets/2, ys, width,
                  label=det_name, color=color, edgecolor='black', linewidth=0.3)

    ax.set_xlabel('Fusion Rule')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Multi-User Fusion: Rule Comparison')
    ax.set_xticks(x)
    ax.set_xticklabels([r.upper() for r in fusion_rules])
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'multi_user_fusion')

# ============================================================================
# Figure 14: Computational Complexity
# ============================================================================
def fig_computational_complexity():
    data = load_csv('complexity')
    if data is None:
        print('  Skipping complexity: no data')
        return

    n_samples_key = 'nSamples' if 'nSamples' in data.dtype.names else None
    if n_samples_key is None:
        for k in data.dtype.names:
            if 'sample' in k.lower() or 'n' == k.lower():
                n_samples_key = k
                break
    if n_samples_key is None:
        print('  Skipping complexity: no sample size column')
        return

    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, _, _ = detector_style(i)
        flops_key = f'flops_{det_name}'
        if flops_key in data.dtype.names:
            ax.plot(data[n_samples_key], data[flops_key], '-',
                   color=color, marker='o', label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Number of Samples')
    ax.set_ylabel('FLOPs per Trial')
    ax.set_title('Computational Complexity Scaling')
    ax.set_yscale('log')
    ax.set_xscale('log', base=2)
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'computational_complexity')

# ============================================================================
# Figure 15: Throughput & Energy (two panels)
# ============================================================================
def fig_throughput_energy():
    data = load_csv('throughput_energy')
    if data is None:
        print('  Skipping throughput: no data')
        return

    fig, axes = plt.subplots(1, 2, figsize=(12, 4.5))

    pd_keys = [k for k in data.dtype.names if k.startswith('pd_')]
    det_names = [k[3:] for k in pd_keys]

    # Throughput
    ax = axes[0]
    for i, det in enumerate(det_names):
        color, _, _ = detector_style(i)
        tp_key = f'throughput_{det}'
        if tp_key in data.dtype.names:
            ax.bar(i, data[tp_key][0], color=color, alpha=0.8,
                  edgecolor='black', linewidth=0.3)
    ax.set_xticks(range(len(det_names)))
    ax.set_xticklabels(det_names, rotation=45, ha='right', fontsize=7)
    ax.set_ylabel('Throughput (bps)')
    ax.set_title('Throughput by Detector')
    clean_ax(ax)

    # Energy per detection
    ax = axes[1]
    for i, det in enumerate(det_names):
        color, _, _ = detector_style(i)
        energy_key = f'energyPerDetection_{det}'
        if energy_key in data.dtype.names:
            ax.bar(i, data[energy_key][0], color=color, alpha=0.8,
                  edgecolor='black', linewidth=0.3)
    ax.set_xticks(range(len(det_names)))
    ax.set_xticklabels(det_names, rotation=45, ha='right', fontsize=7)
    ax.set_ylabel('Energy per Detection (J)')
    ax.set_title('Energy Efficiency by Detector')
    clean_ax(ax)

    plt.suptitle('Throughput and Energy Analysis', fontsize=12, y=1.02)
    plt.tight_layout()
    save_fig(plt.gcf(), 'throughput_energy')

# ============================================================================
# Figure 16: Modulation Classification
# ============================================================================
def fig_modulation_classification():
    mods = ['bpsk', 'qpsk', 'ofdm', 'am-fm']
    fig, ax = plt.subplots(figsize=(8, 5))

    accs = []
    labels = []
    for mod in mods:
        data = load_csv(f'classification_{mod}')
        if data is not None:
            acc_key = 'classificationAccuracy'
            if acc_key in data.dtype.names:
                accs.append(data[acc_key][0])
                labels.append(mod.upper())

    if accs:
        colors = PALETTE[:len(accs)]
        bars = ax.bar(range(len(accs)), accs, color=colors,
                     edgecolor='black', linewidth=0.3, width=0.6)
        ax.set_xticks(range(len(accs)))
        ax.set_xticklabels(labels)
        ax.set_ylabel('Classification Accuracy')
        ax.set_title('Modulation Classification Accuracy')
        ax.set_ylim([0, 1.05])
        clean_ax(ax)

    save_fig(fig, 'modulation_classification')

# ============================================================================
# Figure 17: Secondary User Selection
# ============================================================================
def fig_user_selection():
    selection_rules = ['random', 'best_pd', 'best_pfa', 'diverse']
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER[:6]):
        color, _, _ = detector_style(i)
        xs, ys = [], []
        for rule in selection_rules:
            data = load_csv(f'user_selection_{rule}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(rule)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker='o', label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Selection Rule')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Secondary User Selection')
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'user_selection')

# ============================================================================
# Figure 18: MAC Coordination
# ============================================================================
def fig_mac_coordination():
    mac_schemes = ['tdma', 'contention', 'hybrid']
    fig, ax = plt.subplots(figsize=(8, 5))

    collision_probs = []
    throughputs = []
    scheme_labels = []
    for scheme in mac_schemes:
        data = load_csv(f'mac_{scheme}')
        if data is not None:
            cp = data.get('collisionProbability', [0.5])[0] if 'collisionProbability' in data.dtype.names else 0.5
            tp = data.get('throughput', [1e6])[0] if 'throughput' in data.dtype.names else 1e6
            collision_probs.append(cp)
            throughputs.append(tp)
            scheme_labels.append(scheme)

    if collision_probs:
        x = np.arange(len(scheme_labels))
        width = 0.35
        ax.bar(x - width/2, collision_probs, width, label='Collision Prob.',
              color='#D55E00', alpha=0.8, edgecolor='black', linewidth=0.3)
        ax2 = ax.twinx()
        ax2.bar(x + width/2, throughputs, width, label='Throughput',
               color='#0072B2', alpha=0.8, edgecolor='black', linewidth=0.3)
        ax.set_xticks(x)
        ax.set_xticklabels(scheme_labels)
        ax.set_ylabel('Collision Probability', color='#D55E00')
        ax2.set_ylabel('Throughput (bps)', color='#0072B2')
        ax.set_title('MAC-Layer Coordination')
        clean_ax(ax)

    save_fig(fig, 'mac_coordination')

# ============================================================================
# Figure 19: Game-Theoretic Users
# ============================================================================
def fig_game_theoretic():
    incentive_modes = ['none', 'payment', 'penalty', 'combined']
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER[:6]):
        color, _, _ = detector_style(i)
        xs, ys = [], []
        for mode in incentive_modes:
            data = load_csv(f'game_theoretic_{mode}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(mode)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker='o', label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Incentive Mechanism')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Game-Theoretic Secondary Users')
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'game_theoretic_users')

# ============================================================================
# Figure 20: Heterogeneous Secondary Users
# ============================================================================
def fig_heterogeneous_users():
    data = load_csv('heterogeneous_users')
    if data is None:
        print('  Skipping heterogeneous: no data')
        return

    fig, ax = plt.subplots(figsize=(8, 5))

    pd_keys = [k for k in data.dtype.names if k.startswith('pd_')]
    det_names = [k[3:] for k in pd_keys]
    x = np.arange(len(det_names))
    width = 0.35

    homo_pd = []
    hetero_pd = []
    for det in det_names:
        homo_key = f'homogeneous_{det}'
        hetero_key = f'heterogeneous_{det}'
        homo_pd.append(data[homo_key][0] if homo_key in data.dtype.names else np.nan)
        hetero_pd.append(data[hetero_key][0] if hetero_key in data.dtype.names else np.nan)

    ax.bar(x - width/2, homo_pd, width, label='Homogeneous',
          color='#0072B2', alpha=0.8, edgecolor='black', linewidth=0.3)
    ax.bar(x + width/2, hetero_pd, width, label='Heterogeneous',
          color='#D55E00', alpha=0.8, edgecolor='black', linewidth=0.3)

    ax.set_xticks(x)
    ax.set_xticklabels([d.upper() for d in det_names], rotation=45, ha='right', fontsize=7)
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Heterogeneous vs Homogeneous Secondary Users')
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='best', ncol=1, fontsize=8)
    plt.tight_layout()
    save_fig(fig, 'heterogeneous_users')

# ============================================================================
# Figure 21: Distributed Detection
# ============================================================================
def fig_distributed_detection():
    topologies = ['complete', 'ring', 'random']
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER[:6]):
        color, _, _ = detector_style(i)
        xs, ys = [], []
        for topo in topologies:
            data = load_csv(f'distributed_{topo}')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(topo)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker='o', label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Network Topology')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('Distributed Detection: Topology Comparison')
    ax.set_ylim([0, 1.05])
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'distributed_detection')

# ============================================================================
# Figure 22: SNR Wall (Noise Uncertainty)
# ============================================================================
def fig_snr_wall():
    uncertainty_levels = [0, 0.5, 1, 2]
    fig, ax = plt.subplots(figsize=(8, 5))

    for i, det_name in enumerate(DETECTOR_ORDER):
        color, ls, mk = detector_style(i)
        xs, ys = [], []
        for unc in uncertainty_levels:
            data = load_csv(f'snr_wall_{unc}db')
            if data is not None and f'pd_{det_name}' in data.dtype.names:
                y = data[f'pd_{det_name}'][0]
                if not np.isnan(y):
                    xs.append(unc)
                    ys.append(y)
        if len(xs) > 1:
            ax.plot(xs, ys, '-', color=color, marker=mk, label=det_name,
                   linewidth=1.8, markersize=4)

    ax.set_xlabel('Noise Uncertainty (dB)')
    ax.set_ylabel('P_D at SNR = 0 dB')
    ax.set_title('SNR Wall: Robustness to Noise Uncertainty')
    ax.set_ylim([0, 1.05])
    ax.set_xticks(uncertainty_levels)
    clean_ax(ax)
    safe_legend(ax, loc='center left', bbox_to_anchor=(1.02, 0.5),
               ncol=1, fontsize=8)
    plt.tight_layout(rect=[0, 0, 0.78, 1])
    save_fig(fig, 'snr_wall_noise_uncertainty')

# ============================================================================
# Main
# ============================================================================
def main():
    print('Generating master research sweep figures...')
    print(f'  Reading CSVs from: {RESULTS_DIR}')
    print(f'  Saving figures to: {FIGS_DIR}')
    print()

    fig_functions = [
        fig_pd_vs_snr,
        fig_multi_snr_roc,
        fig_pareto_frontier,
        fig_low_snr_waterfall,
        fig_timing_ablation,
        fig_sensing_time_tradeoff,
        fig_statistical_power,
        fig_channel_coherence,
        fig_edge_cases,
        fig_multi_pu_overlap,
        fig_adversarial_security,
        fig_wideband_occupancy,
        fig_multi_user_fusion,
        fig_computational_complexity,
        fig_throughput_energy,
        fig_modulation_classification,
        fig_user_selection,
        fig_mac_coordination,
        fig_game_theoretic,
        fig_heterogeneous_users,
        fig_distributed_detection,
        fig_snr_wall,
    ]

    for fig_fn in fig_functions:
        try:
            fig_fn()
        except Exception as e:
            print(f'  ERROR in {fig_fn.__name__}: {e}')

    print()
    print('All figures generated!')
    print(f'  PNG files in: {FIGS_DIR}/')

if __name__ == '__main__':
    main()