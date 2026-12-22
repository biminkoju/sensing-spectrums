#!/usr/bin/env python3
"""Parse Octave text .mat file and generate remaining figures."""
import numpy as np
import matplotlib
matplotlib.use('Agg')  # Non-interactive backend
import matplotlib.pyplot as plt
import os
import re

results_dir = 'results'
mat_path = os.path.join(results_dir, 'research_experiment_results.mat')

def parse_octave_mat(filepath):
    """Parse Octave ASCII .mat file format."""
    with open(filepath, 'r') as f:
        lines = f.readlines()
    
    result = {}
    i = 0
    while i < len(lines):
        line = lines[i].strip()
        
        # Skip header/comment lines
        if line.startswith('#'):
            i += 1
            continue
        
        # Look for # name: XXX
        if line.startswith('# name:'):
            name = line.split('# name:')[1].strip()
            i += 1
            # Next line: # type: XXX
            type_line = lines[i].strip()
            i += 1
            vtype = type_line.split('# type:')[1].strip()
            
            if vtype == 'scalar struct':
                # ndims
                i += 1  # skip # ndims line
                ndims_line = lines[i].strip()
                i += 1
                # Read ndims values
                ndims_vals = []
                while i < len(lines) and not lines[i].strip().startswith('# length:'):
                    ndims_vals.extend(lines[i].strip().split())
                    i += 1
                # length
                length_line = lines[i].strip()
                i += 1
                length = int(lines[i].strip())
                i += 1
                result[name] = {'type': 'struct', 'fields': {}}
                # Read fields
                for _ in range(length):
                    # Each field: # name: fieldname, # type: ..., data...
                    field_name = None
                    while i < len(lines):
                        fline = lines[i].strip()
                        if fline.startswith('# name:'):
                            field_name = fline.split('# name:')[1].strip()
                            i += 1
                            break
                        i += 1
                    if field_name is None:
                        break
                    # Read field type
                    ftype_line = lines[i].strip()
                    i += 1
                    ftype = ftype_line.split('# type:')[1].strip()
                    field_data, i = parse_value(lines, i, ftype)
                    result[name]['fields'][field_name] = field_data
            elif vtype == 'cell':
                # cell
                i += 1  # skip # rows
                i += 1  # skip # columns
                # Read cell elements
                nrows = None
                ncols = None
                # Go back - we already consumed rows/cols
                # Actually format is: # rows: N, # columns: M
                # Let's re-read from the type line
                pass
            elif vtype == 'matrix':
                i += 1  # skip # rows
                rows_line = lines[i].strip()
                i += 1
                cols_line = lines[i].strip()
                i += 1
                # Read matrix data
                data = []
                while i < len(lines) and not lines[i].strip().startswith('#'):
                    vals = lines[i].strip().split()
                    if vals:
                        data.extend([float(v) for v in vals])
                    i += 1
                # Reshape
                rows = int(rows_line.split(':')[1].strip())
                cols = int(cols_line.split(':')[1].strip())
                result[name] = np.array(data).reshape(rows, cols)
            elif vtype == 'sq_string':
                i += 1  # skip # elements
                elems_line = lines[i].strip()
                i += 1
                length = int(lines[i].strip())
                i += 1
                # Read string characters
                chars = []
                while len(chars) < length and i < len(lines):
                    chars.extend(list(lines[i].strip()))
                    i += 1
                result[name] = ''.join(chars[:length])
            else:
                i += 1
        else:
            i += 1
    
    return result

def parse_value(lines, i, vtype):
    """Parse a value based on its type."""
    if vtype == 'matrix':
        i += 1  # rows
        rows_line = lines[i].strip()
        i += 1
        cols_line = lines[i].strip()
        i += 1
        data = []
        while i < len(lines) and not lines[i].strip().startswith('#'):
            vals = lines[i].strip().split()
            if vals:
                data.extend([float(v) for v in vals])
            i += 1
        rows = int(rows_line.split(':')[1].strip())
        cols = int(cols_line.split(':')[1].strip())
        return np.array(data).reshape(rows, cols), i
    elif vtype == 'sq_string':
        i += 1  # elements
        elems_line = lines[i].strip()
        i += 1
        length_line = lines[i].strip()
        i += 1
        length = int(length_line.split(':')[1].strip())
        i += 1
        chars = []
        while len(chars) < length and i < len(lines):
            chars.extend(list(lines[i].strip()))
            i += 1
        return ''.join(chars[:length]), i
    else:
        return None, i

# Parse the file
parsed = parse_octave_mat(mat_path)
results = parsed['results']['fields']

modulations = []
for cell_elem in results['modulations']['fields'].values():
    modulations.append(cell_elem)
detectorNames = []
for cell_elem in results['detectorNames']['fields'].values():
    detectorNames.append(cell_elem)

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

# Get perModulation
perMod = results['perModulation']['fields']

# =====================================================================
# Figure 4: Fusion comparison at 0 dB SNR
# =====================================================================
fig, ax = plt.subplots(figsize=(10, 6))
fusionRules = ['OR', 'AND', 'MAJORITY']
fusionPdAt0 = np.zeros((len(fusionRules), nMod))
bestIndividualPd = np.zeros(nMod)
for m in range(nMod):
    mod_data = perMod[str(m+1)] if str(m+1) in perMod else perMod[list(perMod.keys())[m]]
    # perModulation is a cell array - keys are '1', '2', etc.
    pass

# perModulation keys are the cell indices
mod_keys = sorted(perMod.keys(), key=int)
for m_idx, key in enumerate(mod_keys):
    mod_data = perMod[key]
    fusionPd = mod_data['fields']['fusionPd']['fields']
    # fusionPd is a matrix: nRules x nSnr
    fusion_matrix = fusionPd['__data__'] if '__data__' in fusionPd else None
    # Actually let's check the structure
    pass

print("Available keys in perModulation[1]:", list(perMod[mod_keys[0]]['fields'].keys()))
