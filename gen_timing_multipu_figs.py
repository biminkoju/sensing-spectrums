#!/usr/bin/env python3
"""Generate charts for timing recovery + multi-PU interaction study."""
import os
import glob
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

RESULTS_DIR = 'results'
OUT_DIR = 'results'

def load_csv(path):
    if not os.path.exists(path):
        return None
    data = np.loadtxt(path, delimiter=',')
    if data.ndim == 1:
        data = data.reshape(-1, 1)
    return data

def save_fig(fig, name):
    path = os.path.join(OUT_DIR, name)
    fig.savefig(path, dpi=150, bbox_inches='tight')
    plt.close(fig)
    print(f'  Saved: {path}')

def fig_timing_error_vs_npu():
    """Timing error RMS vs number of PUs, with/without timing recovery."""
    files = glob.glob(os.path.join(RESULTS_DIR, 'timing_multipu_*_off*_noTR.csv'))
    if not files:
        print('  No timing error CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    colors = {'BPSK': 'tab:blue', 'QPSK': 'tab:orange', '8PSK': 'tab:green', '16QAM': 'tab:red'}
    for f in sorted(files):
        basename = os.path.basename(f)
        # Parse: timing_multipu_{MOD}_off{OFF}_noTR.csv
        parts = basename.replace('timing_multipu_', '').replace('_noTR.csv', '')
        mod_off = parts.rsplit('_off', 1)
        mod = mod_off[0]
        off = float(mod_off[1]) if len(mod_off) > 1 else 0
        data = load_csv(f)
        if data is None:
            continue
        npu = data[:, 0]
        if data.shape[1] > 1:
            timing_err = data[:, 1]
        else:
            timing_err = np.zeros_like(npu)
        ax.plot(npu, timing_err, marker='o', label=f'{mod} (off={off})', color=colors.get(mod, None), linewidth=2)
    ax.set_xlabel('Number of Primary Users')
    ax.set_ylabel('Timing Error RMS (samples)')
    ax.set_title('Timing Error vs Number of PUs (No Timing Recovery)')
    ax.legend()
    ax.grid(True, alpha=0.3)
    ax.set_ylim(bottom=0)
    save_fig(fig, 'fig_timing_error_vs_npu.png')

def fig_timing_recovery_benefit():
    """Pd benefit from timing recovery vs number of PUs."""
    # Compare noTR vs withTR for Pd
    files_noTR = glob.glob(os.path.join(RESULTS_DIR, 'timing_multipu_pd_*_off*_noTR.csv'))
    files_withTR = glob.glob(os.path.join(RESULTS_DIR, 'timing_multipu_pd_*_off*_withTR.csv'))
    if not files_noTR or not files_withTR:
        print('  No Pd CSV files found for timing recovery benefit.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    colors = {'BPSK': 'tab:blue', 'QPSK': 'tab:orange', '8PSK': 'tab:green', '16QAM': 'tab:red'}
    for f_no in sorted(files_noTR):
        basename = os.path.basename(f_no)
        parts = basename.replace('timing_multipu_pd_', '').replace('_noTR.csv', '')
        mod_off = parts.rsplit('_off', 1)
        mod = mod_off[0]
        off = float(mod_off[1]) if len(mod_off) > 1 else 0
        # Find matching withTR file
        f_with = f_no.replace('_noTR.csv', '_withTR.csv')
        data_no = load_csv(f_no)
        data_with = load_csv(f_with)
        if data_no is None or data_with is None:
            continue
        npu = data_no[:, 0]
        pd_no = data_no[:, 1] if data_no.shape[1] > 1 else np.zeros_like(npu)
        pd_with = data_with[:, 1] if data_with.shape[1] > 1 else np.zeros_like(npu)
        benefit = pd_with - pd_no
        ax.plot(npu, benefit, marker='s', label=f'{mod} (off={off})', color=colors.get(mod, None), linewidth=2)
    ax.axhline(y=0, color='k', linestyle='--', alpha=0.5)
    ax.set_xlabel('Number of Primary Users')
    ax.set_ylabel('Pd Benefit from Timing Recovery (withTR - noTR)')
    ax.set_title('Timing Recovery Benefit vs Number of PUs')
    ax.legend()
    ax.grid(True, alpha=0.3)
    save_fig(fig, 'fig_timing_recovery_benefit.png')

def fig_pd_vs_npu():
    """Pd vs number of PUs with and without timing recovery."""
    files_withTR = glob.glob(os.path.join(RESULTS_DIR, 'timing_multipu_pd_*_off*_withTR.csv'))
    if not files_withTR:
        print('  No Pd CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    colors = {'BPSK': 'tab:blue', 'QPSK': 'tab:orange', '8PSK': 'tab:green', '16QAM': 'tab:red'}
    for f in sorted(files_withTR):
        basename = os.path.basename(f)
        parts = basename.replace('timing_multipu_pd_', '').replace('_withTR.csv', '')
        mod_off = parts.rsplit('_off', 1)
        mod = mod_off[0]
        off = float(mod_off[1]) if len(mod_off) > 1 else 0
        data = load_csv(f)
        if data is None:
            continue
        npu = data[:, 0]
        pd_vals = data[:, 1] if data.shape[1] > 1 else np.zeros_like(npu)
        ax.plot(npu, pd_vals, marker='o', label=f'{mod} (off={off})', color=colors.get(mod, None), linewidth=2)
    ax.set_xlabel('Number of Primary Users')
    ax.set_ylabel('P_D (with Timing Recovery)')
    ax.set_title('Detection Probability vs Number of PUs')
    ax.legend()
    ax.grid(True, alpha=0.3)
    ax.set_ylim([0, 1])
    save_fig(fig, 'fig_pd_vs_npu.png')

def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print('Generating timing + multi-PU interaction charts...')
    fig_timing_error_vs_npu()
    fig_timing_recovery_benefit()
    fig_pd_vs_npu()
    print('Done.')

if __name__ == '__main__':
    main()
