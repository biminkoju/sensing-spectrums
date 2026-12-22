#!/usr/bin/env python3
"""
Generate all comparative figures from efficient sweep CSV data.

Figures:
1. fig_pd_vs_snr_pfa.png   - Pd vs SNR for varying Pfa
2. fig_threshold_vs_n.png  - Threshold vs N (sample length)
3. fig_pd_vs_snr_n.png     - Pd vs SNR for varying N
4. fig_pd_vs_snr_m.png     - Pd vs SNR for varying M (antennas)
5. fig_pd_vs_pfa.png       - Pd vs Pfa for varying SNR
6. fig_pfa_vs_threshold.png - Pfa vs decision threshold
7. fig_pd_vs_threshold.png - Pd vs decision threshold

All high-resolution PNG saved to results/.
"""
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import csv
import os

results_dir = 'results'
os.makedirs(results_dir, exist_ok=True)

detectorNames = ['ed', 'mme', 'ca_cfar', 'glrt', 'cyclo', 'moment',
                 'cav', 'os_cfar', 'me', 'glrt_unknown']
colors = plt.cm.tab10(np.linspace(0, 1, len(detectorNames)))
colorMap = {d: colors[i] for i, d in enumerate(detectorNames)}

def load_csv(filepath):
    """Load CSV into dict of lists."""
    data = {}
    with open(filepath, 'r') as f:
        reader = csv.DictReader(f)
        for row in reader:
            for k, v in row.items():
                if k not in data:
                    data[k] = []
                try:
                    data[k].append(float(v))
                except (ValueError, TypeError):
                    data[k].append(v)
    return {k: np.array(v) for k, v in data.items()}

def get_vals(data, key, filters):
    """Get values from data where all filter conditions match."""
    mask = np.ones(len(data[key]), dtype=bool)
    for fkey, fval in filters.items():
        if fkey in data:
            mask &= (data[fkey] == fval)
    return data[key][mask]

print("=" * 60)
print("GENERATING COMPARATIVE FIGURES")
print("=" * 60)

# =====================================================================
# Figure 1: Pd vs SNR for varying Pfa
# =====================================================================
print("\n[1/7] Pd vs SNR for varying Pfa...")
csvPath = os.path.join(results_dir, 'pd_vs_snr_pfa.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    pfaVals = sorted(set(data['Pfa']))
    snrVals = sorted(set(data['SNR_dB']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(1, len(mods), figsize=(5*len(mods), 4), sharey=True)
    if len(mods) == 1:
        axes = [axes]
    
    for mi, mod in enumerate(mods):
        ax = axes[mi]
        for pfa in pfaVals:
            pdVals = []
            for snr in snrVals:
                mask = (data['Modulation'] == mod) & (np.abs(data['Pfa'] - pfa) < 1e-9) & \
                       (np.abs(data['SNR_dB'] - snr) < 1e-9)
                if np.any(mask):
                    pdVals.append(np.mean(data['Pd'][mask]))
                else:
                    pdVals.append(np.nan)
            ax.plot(snrVals, pdVals, 'o-', label=f'Pfa={pfa:.2f}', linewidth=2, markersize=5)
        ax.set_xlabel('SNR (dB)', fontsize=11)
        ax.set_ylabel('P_D' if mi == 0 else '', fontsize=11)
        ax.set_title(f'{mod} Modulation', fontsize=12)
        ax.set_ylim([0, 1.05])
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=8)
    
    fig.suptitle('P_D vs SNR for Varying P_Fa (Averaged Across Detectors)', fontsize=14)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pd_vs_snr_pfa.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pd_vs_snr_pfa.png")
else:
    print("  SKIPPED: pd_vs_snr_pfa.csv not found")

# =====================================================================
# Figure 2: Threshold vs N
# =====================================================================
print("\n[2/7] Threshold vs N (sample length)...")
csvPath = os.path.join(results_dir, 'threshold_vs_n.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    nVals = sorted(set(data['N']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(1, len(mods), figsize=(5*len(mods), 4), sharey=True)
    if len(mods) == 1:
        axes = [axes]
    
    for mi, mod in enumerate(mods):
        ax = axes[mi]
        for d, det in enumerate(detectorNames):
            thresholds = []
            for n in nVals:
                mask = (data['Detector'] == det) & (data['N'] == n) & (data['Modulation'] == mod)
                if np.any(mask):
                    thresholds.append(data['Threshold'][mask][0])
                else:
                    thresholds.append(np.nan)
            ax.plot(nVals, thresholds, 'o-', label=det, color=colorMap[det], 
                   linewidth=1.5, markersize=5)
        ax.set_xlabel('N (samples)', fontsize=11)
        ax.set_ylabel('Threshold' if mi == 0 else '', fontsize=11)
        ax.set_title(f'{mod} Modulation', fontsize=12)
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=7, ncol=2)
    
    fig.suptitle('Calibrated Threshold vs Sample Length N (Pfa=0.1, M=4, SNR=0)', fontsize=14)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_threshold_vs_n.png'), dpi=150)
    plt.close()
    print("  Saved: fig_threshold_vs_n.png")
else:
    print("  SKIPPED: threshold_vs_n.csv not found")

# =====================================================================
# Figure 3: Pd vs SNR for varying N
# =====================================================================
print("\n[3/7] Pd vs SNR for varying N...")
csvPath = os.path.join(results_dir, 'pd_vs_snr_n.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    nVals = sorted(set(data['N']))
    snrVals = sorted(set(data['SNR_dB']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(len(mods), len(nVals), figsize=(4*len(nVals), 3*len(mods)), sharey=True)
    if len(mods) == 1 and len(nVals) == 1:
        axes = [[axes]]
    elif len(mods) == 1:
        axes = [axes]
    elif len(nVals) == 1:
        axes = [[ax] for ax in axes]
    
    for mi, mod in enumerate(mods):
        for ni, n in enumerate(nVals):
            ax = axes[mi][ni]
            for d, det in enumerate(detectorNames):
                pdVals = []
                for snr in snrVals:
                    mask = (data['Detector'] == det) & (data['N'] == n) & \
                           (np.abs(data['SNR_dB'] - snr) < 1e-9) & (data['Modulation'] == mod)
                    if np.any(mask):
                        pdVals.append(data['Pd'][mask][0])
                    else:
                        pdVals.append(np.nan)
                ax.plot(snrVals, pdVals, 'o-', label=det, color=colorMap[det],
                       linewidth=1.2, markersize=3)
            ax.set_xlabel('SNR (dB)', fontsize=9)
            ax.set_ylabel('P_D' if ni == 0 else '', fontsize=9)
            ax.set_title(f'{mod}, N={n}', fontsize=10)
            ax.set_ylim([0, 1.05])
            ax.grid(True, alpha=0.3)
            if mi == 0 and ni == 0:
                ax.legend(fontsize=6, ncol=2)
    
    fig.suptitle('P_D vs SNR for Varying Sample Length N (All Detectors)', fontsize=13)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pd_vs_snr_n.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pd_vs_snr_n.png")
else:
    print("  SKIPPED: pd_vs_snr_n.csv not found")

# =====================================================================
# Figure 4: Pd vs SNR for varying M
# =====================================================================
print("\n[4/7] Pd vs SNR for varying M (antennas)...")
csvPath = os.path.join(results_dir, 'pd_vs_snr_m.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    mVals = sorted(set(data['M']))
    snrVals = sorted(set(data['SNR_dB']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(len(mods), len(mVals), figsize=(4*len(mVals), 3*len(mods)), sharey=True)
    if len(mods) == 1 and len(mVals) == 1:
        axes = [[axes]]
    elif len(mods) == 1:
        axes = [axes]
    elif len(mVals) == 1:
        axes = [[ax] for ax in axes]
    
    for mi, mod in enumerate(mods):
        for ai, m in enumerate(mVals):
            ax = axes[mi][ai]
            for d, det in enumerate(detectorNames):
                pdVals = []
                for snr in snrVals:
                    mask = (data['Detector'] == det) & (data['M'] == m) & \
                           (np.abs(data['SNR_dB'] - snr) < 1e-9) & (data['Modulation'] == mod)
                    if np.any(mask):
                        pdVals.append(data['Pd'][mask][0])
                    else:
                        pdVals.append(np.nan)
                ax.plot(snrVals, pdVals, 'o-', label=det, color=colorMap[det],
                       linewidth=1.2, markersize=3)
            ax.set_xlabel('SNR (dB)', fontsize=9)
            ax.set_ylabel('P_D' if ai == 0 else '', fontsize=9)
            ax.set_title(f'{mod}, M={m}', fontsize=10)
            ax.set_ylim([0, 1.05])
            ax.grid(True, alpha=0.3)
            if mi == 0 and ai == 0:
                ax.legend(fontsize=6, ncol=2)
    
    fig.suptitle('P_D vs SNR for Varying Antenna Count M (All Detectors)', fontsize=13)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pd_vs_snr_m.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pd_vs_snr_m.png")
else:
    print("  SKIPPED: pd_vs_snr_m.csv not found")

# =====================================================================
# Figure 5: Pd vs Pfa for varying SNR
# =====================================================================
print("\n[5/7] Pd vs Pfa for varying SNR...")
csvPath = os.path.join(results_dir, 'pd_vs_pfa.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    pfaVals = sorted(set(data['Pfa']))
    snrVals = sorted(set(data['SNR_dB']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(1, len(mods), figsize=(5*len(mods), 4), sharey=True)
    if len(mods) == 1:
        axes = [axes]
    
    for mi, mod in enumerate(mods):
        ax = axes[mi]
        for snr in snrVals:
            pdVals = []
            for pfa in pfaVals:
                mask = (data['Modulation'] == mod) & (np.abs(data['Pfa'] - pfa) < 1e-9) & \
                       (np.abs(data['SNR_dB'] - snr) < 1e-9)
                if np.any(mask):
                    pdVals.append(np.mean(data['Pd'][mask]))
                else:
                    pdVals.append(np.nan)
            ax.plot(pfaVals, pdVals, 'o-', label=f'SNR={snr:.0f}dB', 
                   linewidth=2, markersize=5)
        ax.set_xlabel('P_Fa', fontsize=11)
        ax.set_ylabel('P_D' if mi == 0 else '', fontsize=11)
        ax.set_title(f'{mod} Modulation', fontsize=12)
        ax.set_xscale('log')
        ax.set_ylim([0, 1.05])
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=8)
    
    fig.suptitle('P_D vs P_Fa for Varying SNR (Averaged Across Detectors)', fontsize=14)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pd_vs_pfa.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pd_vs_pfa.png")
else:
    print("  SKIPPED: pd_vs_pfa.csv not found")

# =====================================================================
# Figure 6: Pfa vs threshold
# =====================================================================
print("\n[6/7] Pfa vs decision threshold...")
csvPath = os.path.join(results_dir, 'pfa_vs_threshold.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    threshVals = sorted(set(data['Threshold']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(1, len(mods), figsize=(5*len(mods), 4), sharey=True)
    if len(mods) == 1:
        axes = [axes]
    
    for mi, mod in enumerate(mods):
        ax = axes[mi]
        for d, det in enumerate(detectorNames):
            pfaVals = []
            for th in threshVals:
                mask = (data['Detector'] == det) & (np.abs(data['Threshold'] - th) < 1e-6) & \
                       (data['Modulation'] == mod)
                if np.any(mask):
                    pfaVals.append(data['Pfa'][mask][0])
                else:
                    pfaVals.append(np.nan)
            ax.plot(threshVals, pfaVals, 'o-', label=det, color=colorMap[det],
                   linewidth=1.5, markersize=4)
        ax.set_xlabel('Threshold', fontsize=11)
        ax.set_ylabel('P_Fa' if mi == 0 else '', fontsize=11)
        ax.set_title(f'{mod} Modulation', fontsize=12)
        ax.set_yscale('log')
        ax.set_ylim([1e-4, 1])
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=7, ncol=2)
    
    fig.suptitle('P_Fa vs Decision Threshold (All Detectors)', fontsize=14)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pfa_vs_threshold.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pfa_vs_threshold.png")
else:
    print("  SKIPPED: pfa_vs_threshold.csv not found")

# =====================================================================
# Figure 7: Pd vs threshold
# =====================================================================
print("\n[7/7] Pd vs decision threshold...")
csvPath = os.path.join(results_dir, 'pd_vs_threshold.csv')
if os.path.exists(csvPath):
    data = load_csv(csvPath)
    threshVals = sorted(set(data['Threshold']))
    mods = sorted(set(data['Modulation']))
    
    fig, axes = plt.subplots(1, len(mods), figsize=(5*len(mods), 4), sharey=True)
    if len(mods) == 1:
        axes = [axes]
    
    for mi, mod in enumerate(mods):
        ax = axes[mi]
        for d, det in enumerate(detectorNames):
            pdVals = []
            for th in threshVals:
                mask = (data['Detector'] == det) & (np.abs(data['Threshold'] - th) < 1e-6) & \
                       (data['Modulation'] == mod)
                if np.any(mask):
                    pdVals.append(data['Pd'][mask][0])
                else:
                    pdVals.append(np.nan)
            ax.plot(threshVals, pdVals, 'o-', label=det, color=colorMap[det],
                   linewidth=1.5, markersize=4)
        ax.set_xlabel('Threshold', fontsize=11)
        ax.set_ylabel('P_D' if mi == 0 else '', fontsize=11)
        ax.set_title(f'{mod} Modulation', fontsize=12)
        ax.set_ylim([0, 1.05])
        ax.grid(True, alpha=0.3)
        ax.legend(fontsize=7, ncol=2)
    
    fig.suptitle('P_D vs Decision Threshold (All Detectors)', fontsize=14)
    plt.tight_layout()
    plt.savefig(os.path.join(results_dir, 'fig_pd_vs_threshold.png'), dpi=150)
    plt.close()
    print("  Saved: fig_pd_vs_threshold.png")
else:
    print("  SKIPPED: pd_vs_threshold.csv not found")

print("\n" + "=" * 60)
print("ALL COMPARATIVE FIGURES GENERATED")
print("=" * 60)
print(f"\nFigures in {results_dir}:")
for f in sorted(os.listdir(results_dir)):
    if f.endswith('.png') and f.startswith('fig_'):
        size_kb = os.path.getsize(os.path.join(results_dir, f)) / 1024
        print(f"  {f} ({size_kb:.1f} KB)")
