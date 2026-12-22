#!/usr/bin/env python3
"""Generate remaining research figures from experiment results using matplotlib."""
import numpy as np
import matplotlib.pyplot as plt
import h5py
import os

results_dir = 'results'
mat_path = os.path.join(results_dir, 'research_experiment_results.mat')

def read_struct(g, name):
    """Recursively read a MATLAB struct from HDF5 group."""
    if name not in g:
        return None
    obj = g[name]
    if isinstance(obj, h5py.Dataset):
        data = obj[()]
        # Handle char arrays
        if data.dtype.kind == 'O' or data.dtype.kind == 'S':
            if data.size == 0:
                return ''
            # Char array
            if hasattr(data, 'dtype') and data.dtype.names is not None:
                pass
            try:
                return bytes(data).decode('utf-8', errors='replace').rstrip('\x00')
            except:
                return str(data)
        return data
    # It's a group (struct)
    result = {}
    for key in obj.keys():
        result[key] = read_struct(obj, key)
    return result

with h5py.File(mat_path, 'r') as f:
    results = read_struct(f, 'results')

modulations = results['modulations']
detectorNames = results['detectorNames']
perModulation = results['perModulation']
nMod = len(modulations)
nDet = len(detectorNames)

# Convert cell arrays to Python lists
if isinstance(modulations, np.ndarray):
    modulations = [m.decode('utf-8') if isinstance(m, bytes) else str(m) for m in modulations.flat]
if isinstance(detectorNames, np.ndarray):
    detectorNames = [d.decode('utf-8') if isinstance(d, bytes) else str(d) for d in detectorNames.flat]

snrDb = perModulation[0]['snrDb']
nSnr = len(snrDb)
snrIdx0 = int(np.argmin(np.abs(snrDb - 0)))

# Colors
colors = plt.cm.tab10(np.linspace(0, 1, nDet))

os.makedirs(results_dir, exist_ok=True)

# =====================================================================
# Figure 4: Fusion comparison at 0 dB SNR
# =====================================================================
fig, ax = plt.subplots(figsize=(10, 6))
fusionRules = ['OR', 'AND', 'MAJORITY']
fusionPdAt0 = np.zeros((len(fusionRules), nMod))
for m in range(nMod):
    for r in range(len(fusionRules)):
        fusionPdAt0[r, m] = perModulation[m]['fusionPd'][r, snrIdx0]

bestIndividualPd = np.zeros(nMod)
for m in range(nMod):
    bestIndividualPd[m] = np.max(perModulation[m]['detectionProbability'][:, snrIdx0])

x = np.arange(nMod)
width = 0.2
ax.bar(x - 1.5*width, bestIndividualPd, width, label='Best Individual', color='#7f7f7f')
ax.bar(x - 0.5*width, fusionPdAt0[0], width, label='OR Fusion', color='#2ca02c')
ax.bar(x + 0.5*width, fusionPdAt0[1], width, label='AND Fusion', color='#d62728')
ax.bar(x + 1.5*width, fusionPdAt0[2], width, label='MAJORITY Fusion', color='#1f77b4')
ax.set_xlabel('Modulation', fontsize=12)
ax.set_ylabel('P_D at 0 dB SNR', fontsize=12)
ax.set_title('Detector Fusion vs Best Individual Detector at 0 dB SNR', fontsize=14)
ax.set_xticks(x)
ax.set_xticklabels(modulations)
ax.set_ylim([0, 1.05])
ax.legend(fontsize=10)
ax.grid(True, alpha=0.3)
plt.tight_layout()
plt.savefig(os.path.join(results_dir, 'fig_fusion_comparison.png'), dpi=150)
plt.close()

# =====================================================================
# Figure 5: Throughput and Energy per detector
# =====================================================================
fig, axes = plt.subplots(1, 2, figsize=(12, 5))
avgBitsPerSecond = np.zeros(nDet)
avgEnergyPerDet = np.zeros(nDet)
avgSpecEff = np.zeros(nDet)

for d in range(nDet):
    bitsVec = np.zeros(nMod)
    energyVec = np.zeros(nMod)
    specEffVec = np.zeros(nMod)
    for m in range(nMod):
        tput = perModulation[m]['throughput']
        bitsVec[m] = tput['bitsPerSecond'][d]
        energyVec[m] = tput['energyPerDetection'][d]
        specEffVec[m] = tput['spectralEfficiency'][d]
    avgBitsPerSecond[d] = np.mean(bitsVec)
    avgEnergyPerDet[d] = np.mean(energyVec)
    avgSpecEff[d] = np.mean(specEffVec)

axes[0].bar(range(nDet), avgBitsPerSecond, color=colors)
axes[0].set_xticks(range(nDet))
axes[0].set_xticklabels(detectorNames, rotation=45, ha='right')
axes[0].set_ylabel('Average Bits/sec', fontsize=11)
axes[0].set_title('Throughput per Detector', fontsize=12)
axes[0].grid(True, alpha=0.3, axis='y')

axes[1].bar(range(nDet), avgEnergyPerDet * 1e6, color=colors)
axes[1].set_xticks(range(nDet))
axes[1].set_xticklabels(detectorNames, rotation=45, ha='right')
axes[1].set_ylabel('Average Energy per Detection (uJ)', fontsize=11)
axes[1].set_title('Energy per Detection per Detector', fontsize=12)
axes[1].grid(True, alpha=0.3, axis='y')

fig.suptitle('Throughput and Energy Analysis (Averaged Across Modulations)', fontsize=14)
plt.tight_layout()
plt.savefig(os.path.join(results_dir, 'fig_throughput_energy.png'), dpi=150)
plt.close()

# =====================================================================
# Figure 6: ROC curves for first modulation
# =====================================================================
fig, ax = plt.subplots(figsize=(8, 6))
m = 0
if 'roc' in perModulation[m] and perModulation[m]['roc'] is not None:
    roc = perModulation[m]['roc']
    if 'pd2D' in roc and roc['pd2D'] is not None:
        for d in range(nDet):
            pfa_row = np.atleast_1d(roc['pfaActual2D'][d, :])
            pd_row = np.atleast_1d(roc['pd2D'][d, :])
            ax.plot(pfa_row, pd_row, color=colors[d], linewidth=2,
                   label=detectorNames[d])
        ax.plot([0, 1], [0, 1], 'k--', linewidth=1)
        ax.set_xlabel('P_FA', fontsize=12)
        ax.set_ylabel('P_D', fontsize=12)
        ax.set_title(f'ROC Curves ({modulations[m]} Modulation)', fontsize=14)
        ax.legend(fontsize=10)
        ax.set_xlim([0, 1])
        ax.set_ylim([0, 1])
        ax.grid(True, alpha=0.3)
        plt.tight_layout()
        plt.savefig(os.path.join(results_dir, 'fig_roc_curves.png'), dpi=150)
        plt.close()

# =====================================================================
# Figure 7: SPRT early stopping analysis
# =====================================================================
fig, axes = plt.subplots(1, 2, figsize=(12, 5))
sprtAvgSamples = np.zeros((nDet, nMod))
sprtPd = np.zeros((nDet, nMod))
for d in range(nDet):
    for m in range(nMod):
        sprtAvgSamples[d, m] = perModulation[m]['sprtAvgSamples'][d]
        sprtPd[d, m] = perModulation[m]['sprtDecisions'][d]

axes[0].bar(range(nDet), sprtAvgSamples[:, 0], color=colors)
axes[0].set_xticks(range(nDet))
axes[0].set_xticklabels(detectorNames, rotation=45, ha='right')
axes[0].set_ylabel('Average Samples to Decision', fontsize=11)
axes[0].set_title('SPRT: Samples to Decision per Detector', fontsize=12)
axes[0].grid(True, alpha=0.3, axis='y')

axes[1].bar(range(nDet), sprtPd[:, 0], color=colors)
axes[1].set_xticks(range(nDet))
axes[1].set_xticklabels(detectorNames, rotation=45, ha='right')
axes[1].set_ylabel('Empirical P_D via SPRT', fontsize=11)
axes[1].set_title('SPRT: Empirical Detection Probability', fontsize=12)
axes[1].grid(True, alpha=0.3, axis='y')

fig.suptitle('SPRT Sequential Early-Stopping Analysis', fontsize=14)
plt.tight_layout()
plt.savefig(os.path.join(results_dir, 'fig_sprt_analysis.png'), dpi=150)
plt.close()

# =====================================================================
# Figure 8: Pfa validation vs target
# =====================================================================
fig, ax = plt.subplots(figsize=(8, 6))
targetPfa = 0.1
avgPfa = np.zeros(nDet)
for d in range(nDet):
    pfaVec = np.zeros(nMod)
    for m in range(nMod):
        pfaVec[m] = perModulation[m]['falseAlarmProbability'][d]
    avgPfa[d] = np.mean(pfaVec)

ax.bar(range(nDet), avgPfa, color=colors)
ax.axhline(y=targetPfa, color='r', linewidth=2,
          label=f'Target P_FA = {targetPfa}')
ax.set_xticks(range(nDet))
ax.set_xticklabels(detectorNames, rotation=45, ha='right')
ax.set_ylabel('Validated P_FA', fontsize=12)
ax.set_title('P_FA Validation vs Target (Averaged Across Modulations)', fontsize=14)
ax.legend(fontsize=10)
ax.grid(True, alpha=0.3, axis='y')
plt.tight_layout()
plt.savefig(os.path.join(results_dir, 'fig_pfa_validation.png'), dpi=150)
plt.close()

# =====================================================================
# Figure 9: Best detector vs SNR
# =====================================================================
fig, ax = plt.subplots(figsize=(8, 6))
bestDetectorPd = np.zeros(len(snrDb))
for s in range(len(snrDb)):
    bestPd = 0
    for m in range(nMod):
        bestPd = max(bestPd, np.max(perModulation[m]['detectionProbability'][:, s]))
    bestDetectorPd[s] = bestPd
ax.plot(snrDb, bestDetectorPd, 'o-', color='#2ca02c', linewidth=2, markersize=6)
ax.set_xlabel('SNR (dB)', fontsize=12)
ax.set_ylabel('Best P_D across Detectors', fontsize=12)
ax.set_title('Best Detector Performance vs SNR', fontsize=14)
ax.set_ylim([0, 1.05])
ax.set_xlim([snrDb[0], snrDb[-1]])
ax.grid(True, alpha=0.3)
plt.tight_layout()
plt.savefig(os.path.join(results_dir, 'fig_best_detector.png'), dpi=150)
plt.close()

# =====================================================================
# Figure 10: Significance matrix (McNemar + Holm-Bonferroni)
# =====================================================================
fig, ax = plt.subplots(figsize=(10, 8))
m = 0
if 'significance' in perModulation[m] and perModulation[m]['significance'] is not None:
    sig = perModulation[m]['significance']
    if 'pvalAdj' in sig and sig['pvalAdj'] is not None:
        pvalAdj = sig['pvalAdj']
        sigAdj = sig['sigAdj']
        sigMatrix = np.zeros((nDet, nDet))
        for i in range(nDet):
            for j in range(nDet):
                if i != j:
                    sigMatrix[i, j] = 1 if sigAdj[i, j] else 0
        im = ax.imshow(sigMatrix, cmap='RdYlGn', vmin=0, vmax=1)
        ax.set_xticks(range(nDet))
        ax.set_yticks(range(nDet))
        ax.set_xticklabels(detectorNames, rotation=45, ha='right')
        ax.set_yticklabels(detectorNames)
        ax.set_title(f'McNemar Significance Matrix ({modulations[m]}, alpha=0.05)', fontsize=14)
        for i in range(nDet):
            for j in range(nDet):
                if i != j:
                    p = pvalAdj[i, j]
                    text = f'{p:.3f}' if not np.isnan(p) else 'nan'
                    ax.text(j, i, text, ha='center', va='center', fontsize=8,
                           color='white' if sigMatrix[i, j] > 0.5 else 'black')
        plt.colorbar(im, ax=ax, label='Significant (1=yes, 0=no)')
        plt.tight_layout()
        plt.savefig(os.path.join(results_dir, 'fig_significance_matrix.png'), dpi=150)
        plt.close()

print("All remaining figures generated successfully!")
print(f"Files in {results_dir}:")
for f in sorted(os.listdir(results_dir)):
    if f.endswith('.png'):
        print(f"  {f}")
