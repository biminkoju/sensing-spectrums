#!/usr/bin/env python3
"""Generate comparative figures for multi-secondary-user modules from CSV data."""
import os
import glob
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

RESULTS_DIR = 'results'
OUT_DIR = 'results'

def load_csv(path):
    """Load CSV (no header) into numpy array."""
    if not os.path.exists(path):
        return None
    return np.loadtxt(path, delimiter=',')

def save_fig(fig, name):
    path = os.path.join(OUT_DIR, name)
    fig.savefig(path, dpi=150, bbox_inches='tight')
    plt.close(fig)
    print(f'  Saved: {path}')

def fig_heterogeneous():
    """Heterogeneous users: Pd vs SNR for OR/AND/MAJORITY fusion and per-user."""
    pd_file = os.path.join(RESULTS_DIR, 'heterogeneous_fusion_pd_vs_snr.csv')
    user_file = os.path.join(RESULTS_DIR, 'heterogeneous_user_pd_vs_snr.csv')

    pd_data = load_csv(pd_file)
    user_data = load_csv(user_file)

    fig, axes = plt.subplots(1, 2, figsize=(12, 5))

    if pd_data is not None:
        snr = pd_data[:, 0]
        rules = ['OR', 'AND', 'MAJORITY']
        for i, rule in enumerate(rules):
            axes[0].plot(snr, pd_data[:, 1 + i], marker='o', label=rule, linewidth=2)
        axes[0].set_xlabel('SNR (dB)')
        axes[0].set_ylabel('P_D')
        axes[0].set_title('Heterogeneous Users: Fusion Pd vs SNR')
        axes[0].legend()
        axes[0].grid(True, alpha=0.3)
        axes[0].set_ylim([0, 1])

    if user_data is not None:
        snr = user_data[:, 0]
        n_users = (user_data.shape[1] - 1)
        for i in range(n_users):
            axes[1].plot(snr, user_data[:, 1 + i], marker='s', label=f'User {i+1}', linewidth=2)
        axes[1].set_xlabel('SNR (dB)')
        axes[1].set_ylabel('P_D')
        axes[1].set_title('Heterogeneous Users: Per-User Pd vs SNR')
        axes[1].legend()
        axes[1].grid(True, alpha=0.3)
        axes[1].set_ylim([0, 1])

    save_fig(fig, 'fig_heterogeneous_users.png')

def fig_distributed():
    """Distributed detection: consensus Pd vs SNR for each topology."""
    topo_files = glob.glob(os.path.join(RESULTS_DIR, 'distributed_*_pd_vs_snr.csv'))
    if not topo_files:
        print('  No distributed detection CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    colors = {'complete': 'tab:blue', 'ring': 'tab:orange', 'random': 'tab:green'}
    for f in sorted(topo_files):
        topo = os.path.basename(f).replace('distributed_', '').replace('_pd_vs_snr.csv', '')
        data = load_csv(f)
        if data is None:
            continue
        snr = data[:, 0]
        # Average across user counts (columns 1+)
        pd_avg = np.mean(data[:, 1:], axis=1)
        ax.plot(snr, pd_avg, marker='o', label=topo.title(), color=colors.get(topo, None), linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('Consensus P_D')
    ax.set_title('Distributed Detection: Consensus Pd vs SNR by Topology')
    ax.legend()
    ax.grid(True, alpha=0.3)
    ax.set_ylim([0, 1])
    save_fig(fig, 'fig_distributed_detection.png')

def fig_user_selection():
    """User selection: Pd vs SNR for each selection rule."""
    rule_files = glob.glob(os.path.join(RESULTS_DIR, 'user_selection_*_pd_vs_snr.csv'))
    if not rule_files:
        print('  No user selection CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    for f in sorted(rule_files):
        rule = os.path.basename(f).replace('user_selection_', '').replace('_pd_vs_snr.csv', '')
        data = load_csv(f)
        if data is None:
            continue
        snr = data[:, 0]
        pd_vals = data[:, 1]
        ax.plot(snr, pd_vals, marker='o', label=rule, linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('Selected Fusion P_D')
    ax.set_title('User Selection: Pd vs SNR by Selection Rule')
    ax.legend()
    ax.grid(True, alpha=0.3)
    ax.set_ylim([0, 1])
    save_fig(fig, 'fig_user_selection.png')

def fig_mac_coordination():
    """MAC coordination: Pd vs SNR for each scheme."""
    scheme_files = glob.glob(os.path.join(RESULTS_DIR, 'mac_*_pd_vs_snr.csv'))
    if not scheme_files:
        print('  No MAC coordination CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(8, 6))
    colors = {'tdma': 'tab:blue', 'contention': 'tab:orange', 'hybrid': 'tab:green'}
    for f in sorted(scheme_files):
        scheme = os.path.basename(f).replace('mac_', '').replace('_pd_vs_snr.csv', '')
        data = load_csv(f)
        if data is None:
            continue
        snr = data[:, 0]
        pd_vals = data[:, 1]
        ax.plot(snr, pd_vals, marker='o', label=scheme.title(), color=colors.get(scheme, None), linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('Coordinated P_D')
    ax.set_title('MAC Coordination: Pd vs SNR by Scheme')
    ax.legend()
    ax.grid(True, alpha=0.3)
    ax.set_ylim([0, 1])
    save_fig(fig, 'fig_mac_coordination.png')

def fig_game_theoretic():
    """Game-theoretic: Pd vs SNR for each incentive mode (truthful/selfish/incentivized)."""
    mode_files = glob.glob(os.path.join(RESULTS_DIR, 'game_theoretic_*_pd_vs_snr.csv'))
    if not mode_files:
        print('  No game-theoretic CSV files found.')
        return

    fig, ax = plt.subplots(figsize=(10, 6))
    colors = {'none': 'tab:red', 'payment': 'tab:orange', 'payment_penalty': 'tab:green'}
    line_styles = {'truthful': '-', 'selfish': '--', 'incentivized': '-.'}
    for f in sorted(mode_files):
        mode = os.path.basename(f).replace('game_theoretic_', '').replace('_pd_vs_snr.csv', '')
        data = load_csv(f)
        if data is None:
            continue
        snr = data[:, 0]
        truthful = data[:, 1]
        selfish = data[:, 2]
        incentivized = data[:, 3]
        color = colors.get(mode, None)
        ax.plot(snr, truthful, marker='o', linestyle=line_styles['truthful'],
                label=f'{mode.title()} - Truthful', color=color, linewidth=2)
        ax.plot(snr, selfish, marker='s', linestyle=line_styles['selfish'],
                label=f'{mode.title()} - Selfish', color=color, alpha=0.6, linewidth=2)
        ax.plot(snr, incentivized, marker='^', linestyle=line_styles['incentivized'],
                label=f'{mode.title()} - Incentivized', color=color, alpha=0.8, linewidth=2)
    ax.set_xlabel('SNR (dB)')
    ax.set_ylabel('P_D')
    ax.set_title('Game-Theoretic Users: Pd vs SNR by Incentive Mode')
    ax.legend(bbox_to_anchor=(1.05, 1), loc='upper left')
    ax.grid(True, alpha=0.3)
    ax.set_ylim([0, 1])
    save_fig(fig, 'fig_game_theoretic.png')

def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print('Generating multi-user figures...')
    fig_heterogeneous()
    fig_distributed()
    fig_user_selection()
    fig_mac_coordination()
    fig_game_theoretic()
    print('Done.')

if __name__ == '__main__':
    main()
