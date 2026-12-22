#!/usr/bin/env python3
"""Parse Octave ASCII .mat file and generate all remaining research figures."""
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
import os
import re

results_dir = 'results'
mat_path = os.path.join(results_dir, 'research_experiment_results.mat')

def parse_octave_mat(filepath):
    """Parse Octave ASCII .mat file format into nested dicts."""
    with open(filepath, 'r') as f:
        content = f.read()
    
    # Tokenize: split by # lines
    lines = content.split('\n')
    
    def parse_at(idx):
        """Parse value starting at line idx (which should be '# name: XXX')."""
        # Skip to # name:
        while idx < len(lines) and not lines[idx].strip().startswith('# name:'):
            idx += 1
        if idx >= len(lines):
            return None, idx
        
        name_line = lines[idx].strip()
        name = name_line.split('# name:')[1].strip()
        idx += 1
        
        # # type:
        type_line = lines[idx].strip()
        vtype = type_line.split('# type:')[1].strip()
        idx += 1
        
        if vtype == 'scalar struct':
            # # ndims: N
            idx += 1  # skip ndims line
            ndims_vals = []
            while idx < len(lines) and not lines[idx].strip().startswith('# length:'):
                ndims_vals.extend(lines[idx].strip().split())
                idx += 1
            # # length: L
            idx += 1  # skip '# length:' label? No, it's on same line
            # Actually # length: is a separate line
            length = int(lines[idx].strip())
            idx += 1
            result = {}
            for _ in range(length):
                field, idx = parse_at(idx)
                if field is not None:
                    fname, fval = field
                    result[fname] = fval
            return name, result
        
        elif vtype == 'cell':
            # # rows: R
            rows = int(lines[idx].split(':')[1].strip())
            idx += 1
            # # columns: C
            cols = int(lines[idx].split(':')[1].strip())
            idx += 1
            elements = []
            for _ in range(rows * cols):
                elem, idx = parse_at(idx)
                if elem is not None:
                    elements.append(elem[1])
            return name, elements
        
        elif vtype == 'matrix':
            # # rows: R
            rows = int(lines[idx].split(':')[1].strip())
            idx += 1
            # # columns: C
            cols = int(lines[idx].split(':')[1].strip())
            idx += 1
            data = []
            while idx < len(lines) and not lines[idx].strip().startswith('#'):
                vals = lines[idx].strip().split()
                if vals:
                    data.extend([float(v) for v in vals])
                idx += 1
            arr = np.array(data).reshape(rows, cols)
            return name, arr
        
        elif vtype == 'sq_string':
            # # elements: E
            idx += 1
            # # length: L
            length = int(lines[idx].split(':')[1].strip())
            idx += 1
            chars = []
            while len(chars) < length and idx < len(lines):
                chars.extend(list(lines[idx].strip()))
                idx += 1
            s = ''.join(chars[:length])
            return name, s
        
        else:
            # Unknown type, skip
            return name, None
    
    # Parse top-level
    idx = 0
    top = {}
    while idx < len(lines):
        if lines[idx].strip().startswith('# name:'):
            name, val = parse_at(idx)
            if name is not None:
                top[name] = val
                idx += 1
            else:
                idx += 1
        else:
            idx += 1
    return top

print("Parsing .mat file...")
data = parse_octave_mat(mat_path)
results = data['results']

modulations = results['modulations']
detectorNames = results['detectorNames']
perModulation = results['perModulation']
snrDb = results['snrDb'].flatten()
nMod = len(modulations)
nDet = len(detectorNames)
snrIdx0 = int(np.argmin(np.abs(snrDb - 0)))

print(f"Modulations: {modulations}")
print(f"Detectors: {detectorNames}")
print(f"SNR: {snrDb}")
print(f"nMod={nMod}, nDet={nDet}")

colors = plt.cm.tab10(np.linspace(0, 1, nDet))

os.makedirs(results_dir, exist_ok=True)

# =====================================================================
# Figure 4: Fusion comparison at 0 dB SNR
# =====================================================================
fig, ax = plt.subplots(figsize=(10, 6))
fusionRules = ['OR', 'AND', 'MAJORITY']
fusionPdAt0 = np.zeros((len(fusionRules), nMod))
bestIndividualPd = np.zeros(nMod)
for m in range(nMod):
    mod_data = perModulation[m]
    fusionPd = mod_data['fusionPd']
    fusionPdAt0[:, m] = fusionPd[:, snrIdx0]
    bestIndividualPd[m] = np.max(mod_data['detectionProbability'][:, snrIdx0])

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
print("Figure 4 done: fig_fusion_comparison.png")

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
print("Figure 5 done: fig_throughput_energy.png")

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
        print("Figure 6 done: fig_roc_curves.png")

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
print("Figure 7 done: fig_sprt_analysis.png")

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
print("Figure 8 done: fig_pfa_validation.png")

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
print("Figure 9 done: fig_best_detector.png")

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
        print("Figure 10 done: fig_significance_matrix.png")

print("\nAll remaining figures generated!")
print(f"Files in {results_dir}:")
for f in sorted(os.listdir(results_dir)):
    if f.endswith('.png'):
        print(f"  {f}")
